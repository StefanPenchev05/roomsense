import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/users/domain/access.dart';
import 'package:roomsense/features/users/domain/authentication.dart';

import '../domain/evaluator.dart';
import '../domain/recommendation.dart';

class RecommendationSession {
  RecommendationSession(this._grant, this._store, {this.clock = DateTime.now});
  final AuthSession _grant;
  final RecommendationStore _store;
  final DateTime Function() clock;
  String get _owner => _grant.account.id;
  bool _closed = false, _writing = false;
  List<Recommendation>? _history;
  Future<void>? _pending;
  Recommendation? _last;
  TeachingBook? _source;
  WeakReference<Snapshot>? _snapshot;
  RoomDirectory? _directory;

  void _check() {
    final access = _grant.access;
    if (_closed ||
        (access != null && access.user != _owner) ||
        !clock().isBefore(_grant.expires) ||
        ![
          Permission.preferences,
          Permission.rooms,
          Permission.live,
        ].every(_grant.allows)) {
      throw AccessFailure.denied;
    }
  }

  List<Recommendation> get history {
    _check();
    return _history ?? const [];
  }

  Recommendation? resume(TeachingBook source) {
    _check();
    return identical(_source, source) ? _last : null;
  }

  bool outdated(Snapshot? data, RoomDirectory? directory) =>
      data != _snapshot?.target ||
      directory != _directory ||
      _last?.expired(clock()) == true;

  Future<void> load() async {
    _check();
    if (_history != null) return;
    await (_pending ??= _read());
  }

  Future<void> _read() async {
    try {
      final rows = await _store
          .read(_owner)
          .timeout(const Duration(seconds: 15));
      _check();
      _history = List.unmodifiable(rows);
    } finally {
      _pending = null;
    }
  }

  Future<Recommendation> generate(
    Request request,
    RoomDirectory directory,
    Snapshot snapshot, {
    TeachingBook? source,
  }) async {
    _check();
    if (source != null && source.owner != _owner) throw AccessFailure.denied;
    if (_writing || _history == null) throw StateError('History unavailable');
    _writing = true;
    try {
      final result = const Evaluator().evaluate(
        request,
        directory,
        snapshot,
        clock(),
      );
      final updated = List<Recommendation>.unmodifiable([
        result,
        ...history.take(19),
      ]);
      var expired = false;
      void guard() {
        _check();
        if (expired) throw StateError('Write expired');
      }

      await _store
          .write(_owner, updated, checkAccess: guard)
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              expired = true;
              throw StateError('Write timeout');
            },
          );
      _check();
      _source = source;
      _snapshot = WeakReference(snapshot);
      _directory = directory;
      _last = result;
      _history = updated;
      return result;
    } finally {
      _writing = false;
    }
  }

  void close() {
    _closed = true;
    _source = null;
    _last = null;
    _history = null;
    _snapshot = null;
    _directory = null;
  }
}
