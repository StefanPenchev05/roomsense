import 'package:roomsense/features/users/domain/access.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:roomsense/features/settings/application/notification_policy.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';
import 'package:roomsense/features/users/domain/account.dart';

import '../application/alert_engine.dart';
import '../domain/alerts.dart';

export '../domain/alerts.dart';

class AlertController extends ChangeNotifier {
  AlertController(
    this.feed,
    this.account,
    this.store, {
    required this.onRecordsChanged,
    this.simulatedOwner,
    this.authorize,
  }) {
    feed.addListener(_received);
    restore();
  }
  final TelemetryFeed feed;
  final Account account;
  final Account? simulatedOwner;
  final AlertStore store;
  final VoidCallback onRecordsChanged;
  String get user => account.id;
  String get name => displayName ?? account.owner.name;
  String? displayName;
  Preferences preferences = const Preferences();
  AlertEngine _engine = AlertEngine(AlertBook());
  AlertBook get book => _engine.book;
  final PermissionCheck? authorize;
  bool can(Permission p) =>
      !_disposed &&
      (authorize?.call(p) ??
          AppRole.fromLabel(account.owner.role).defaults.contains(p));
  bool get technical => can(Permission.health);
  bool get canAcknowledge => can(Permission.acknowledge);
  bool get canManageRules => can(Permission.rules);
  bool visible(AlertRecord record) =>
      record.origin.type.category != AlertCategory.infrastructure || technical;
  List<AlertRecord> get records => book.records.where(visible).toList();
  Iterable<AlertNotice> get inbox => book.inbox(user).where((n) {
    final r = n.recordId == null ? null : book.find(n.recordId!);
    return r == null || visible(r);
  });
  int get unread => inbox.where((n) => !n.read).length;
  bool loading = true,
      saving = false,
      recovered = false,
      unavailable = false,
      unsaved = false;
  bool _disposed = false, _reset = false, _deferred = false;
  bool get pending => loading || feed.initialLoading && book.records.isEmpty;
  bool get canSave => !loading && !saving && !unavailable;
  DateTime? _observed;

  Future<void> restore() async {
    loading = true;
    try {
      final saved = await store.read().timeout(const Duration(seconds: 10));
      if (saved != null) _engine = AlertEngine(saved);
      unavailable = false;
    } on FormatException {
      recovered = true;
      unavailable = false;
    } catch (_) {
      unavailable = true;
    }
    if (_disposed) return;
    loading = false;
    _observed = null;
    _received();
  }

  void _received() {
    if (_disposed || loading) return;
    if (feed.initialLoading) _reset = feed.lastConnection != null;
    if (feed.loading) _observed = null;
    if (saving) {
      _deferred = true;
      return;
    }
    if (!feed.loading &&
        (feed.failed || feed.snapshot != null) &&
        _observed != feed.observedAt) {
      _observed = feed.observedAt;
      _evaluate();
    }
    notifyListeners();
  }

  void _evaluate({bool rulesChanged = false}) {
    final owner = simulatedOwner;
    _engine.observe(
      feed.snapshot,
      feed.observedAt,
      user: user,
      simulatedOwner: owner == null
          ? null
          : (id: owner.id, name: owner.id == user ? name : owner.owner.name),
      preferences: preferences,
      failed: feed.failed,
      slow: feed.slow,
      reset: _reset && !feed.failed && feed.snapshot?.online == true,
      rulesChanged: rulesChanged,
    );
    _reset = false;
    onRecordsChanged();
    if (!unavailable) unawaited(_persist());
  }

  Future<bool> _persist() async {
    try {
      await store.write(book).timeout(const Duration(seconds: 10));
      if (unsaved && !_disposed) {
        unsaved = false;
        notifyListeners();
      }
      return true;
    } catch (_) {
      unsaved = true;
      if (!_disposed) notifyListeners();
      return false;
    }
  }

  Future<void> retry() async {
    if (unavailable) {
      await restore();
    } else {
      await _persist();
    }
  }

  /// Keep failed edits retryable. If a poll completes during a disk write,
  /// reconcile the new frame only after committing or rolling back the edit.
  Future<bool> _change(
    VoidCallback apply,
    VoidCallback undo, {
    bool rules = false,
  }) async {
    if (!canSave || !can(Permission.alerts)) return false;
    saving = true;
    apply();
    notifyListeners();
    final ok = await _persist();
    if (!ok) undo();
    saving = false;
    if (_disposed) return ok;
    if (ok &&
        rules &&
        !feed.loading &&
        (feed.failed || feed.snapshot != null)) {
      _observed = feed.observedAt;
      _evaluate(rulesChanged: true);
    } else if (ok) {
      onRecordsChanged();
    }
    if (_deferred) {
      _deferred = false;
      _received();
    } else {
      notifyListeners();
    }
    return ok;
  }

  Future<bool> acknowledge(Iterable<int> ids) {
    if (!canAcknowledge) return Future.value(false);
    final selected = ids.toSet();
    final records = book.active
        .where(
          (r) =>
              visible(r) &&
              selected.contains(r.id) &&
              !r.acknowledgements.containsKey(user),
        )
        .toList();
    if (records.isEmpty) return Future.value(false);
    final now = DateTime.now();
    return _change(
      () {
        for (final r in records) {
          r.acknowledgements[user] = (
            name: name,
            time: now.isBefore(r.last) ? r.last : now,
          );
        }
      },
      () {
        for (final r in records) {
          r.acknowledgements.remove(user);
        }
      },
    );
  }

  Future<bool> updateNotices(
    Iterable<AlertNotice> items, {
    bool? read,
    bool remove = false,
  }) {
    final before = {
      for (final n in items)
        if (n.user == user && !n.removed) n: n.read,
    };
    return _change(
      () {
        for (final n in before.keys) {
          n.read = read ?? n.read;
          n.removed = remove;
        }
      },
      () {
        for (final e in before.entries) {
          e.key.read = e.value;
          e.key.removed = false;
        }
      },
    );
  }

  Future<bool> test(Notice type, int level) {
    final delivery = notificationDelivery(preferences, type, level);
    if (delivery.index < Delivery.inApp.index) return Future.value(false);
    final n = AlertNotice(
      user,
      DateTime.now(),
      Severity.values[level],
      NoticeEvent.test,
      delivery.name,
      testLabel: type.label,
    );
    return _change(() => book.notices.add(n), () => book.notices.remove(n));
  }

  Future<bool> setRules(List<AlertRule> rules) {
    if (!canManageRules) return Future.value(false);
    final keys = <String>{};
    if (rules.any((r) => !r.valid || !keys.add(r.key)) ||
        AlertRule.defaults().any((r) => !keys.contains(r.key))) {
      return Future.value(false);
    }
    final before = book.rules;
    return _change(
      () => book.rules = rules,
      () => book.rules = before,
      rules: true,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    feed.removeListener(_received);
    super.dispose();
  }
}
