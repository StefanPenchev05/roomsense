import 'package:roomsense/features/users/domain/access.dart';
import 'package:roomsense/features/users/domain/authentication.dart';

import '../domain/teaching_profile.dart';

/// The authenticated account is the only source of the storage key.
class TeachingSession {
  TeachingSession(
    this._grant,
    this._store, {
    this.clock = DateTime.now,
    this.slowStart = false,
  });
  final AuthSession _grant;
  final TeachingStore _store;
  final DateTime Function() clock;
  final bool slowStart;
  bool _closed = false;
  bool _saving = false;
  TeachingBook? _book;
  Future<TeachingBook>? _pending;

  String get _owner => _grant.account.id;

  void _requireAccess() {
    final access = _grant.access;
    if (_closed ||
        (access != null && access.user != _owner) ||
        !clock().isBefore(_grant.expires) ||
        !_grant.allows(Permission.preferences)) {
      throw AccessFailure.denied;
    }
  }

  TeachingBook? get current {
    _requireAccess();
    return _book;
  }

  Future<TeachingBook> load() async {
    _requireAccess();
    if (_book != null) return _book!;
    return _pending ??= _read();
  }

  Future<TeachingBook> _read() async {
    try {
      if (slowStart) await Future<void>.delayed(const Duration(seconds: 2));
      _requireAccess();
      final data =
          await _store.read(_owner).timeout(const Duration(seconds: 15)) ??
          TeachingBook(_owner);
      _requireAccess();
      if (data.owner != _owner || !data.valid) throw const FormatException();
      return _book = data;
    } finally {
      _pending = null;
    }
  }

  Future<void> save(TeachingBook data) async {
    _requireAccess();
    if (data.owner != _owner) throw AccessFailure.denied;
    if (_book == null || _saving) {
      throw StateError('Teaching preferences unavailable');
    }
    if (!data.valid) throw const FormatException('Invalid teaching profile');
    _saving = true;
    try {
      await _store.write(data, checkAccess: _requireAccess);
      _requireAccess();
      _book = data;
    } finally {
      _saving = false;
    }
  }

  void close() {
    _closed = true;
    _book = null;
  }
}
