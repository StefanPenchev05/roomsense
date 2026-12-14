import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../domain/access.dart';
import '../domain/account.dart';
import '../domain/authentication.dart';
import 'local_auth_store.dart';
import 'local_profile_store.dart';
import 'simulated_account_source.dart';

part 'access_ledger.dart';
part 'simulated_administration.dart';

/// Public samples, not secrets. A password change replaces the sample verifier.
const demoPassword = 'RoomSense42';
const demoEmails = [
  'alex.morgan@roomsense.example',
  'sam.lee@roomsense.example',
];

const operatorEmail = 'mira.chen@roomsense.example';
const _presets = [...demoEmails, operatorEmail];

final _demos = [
  for (final owner in [
    (name: 'Alex Morgan', role: 'Administrator'),
    (name: 'Sam Lee', role: 'Viewer'),
    (name: 'Mira Chen', role: 'Operator'),
  ])
    const SimulatedAccountSource().accountFor(owner),
];

Account get demoAdministrator => _demos.first;

String _randomId() {
  final random = Random.secure();
  return base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
}

class _Credential {
  const _Credential(this.created, this.changed, this.salt, this.hash);
  final DateTime created;
  final DateTime changed;
  final String salt;
  final String hash;

  factory _Credential.decode(Map<String, dynamic> json) => _Credential(
    DateTime.parse(json['created']),
    DateTime.parse(json['changed']),
    json['salt'],
    json['hash'],
  );

  Map<String, Object> toJson() => {
    'created': created.toIso8601String(),
    'changed': changed.toIso8601String(),
    'salt': salt,
    'hash': hash,
  };
}

class _Link {
  _Link(this.email, this.accountId, this.sent, this.administrative);
  final bool administrative;
  final String email;
  final String? accountId;
  final DateTime sent;
  bool used = false;
}

/// Local prototype. The profile store is the sole source of editable details,
/// including the login email. Access metadata shares the credential archive.
class SimulatedAuthentication implements AuthenticationRepository {
  SimulatedAuthentication({
    this.store,
    ProfileStore? profiles,
    this.clock = DateTime.now,
    this.iterations = 60000,
    this.slowRestore = false,
  }) : profiles = profiles ?? MemoryProfileStore();

  final LocalAuthStore? store;
  final ProfileStore profiles;
  final DateTime Function() clock;
  final int iterations;
  final bool slowRestore;
  bool available = true;
  static const rememberDuration = Duration(days: 30);
  static const sessionDuration = Duration(hours: 8);
  static const linkDuration = Duration(minutes: 15);
  static const resendDelay = Duration(seconds: 30);

  final _links = <String, _Link>{};
  Map<String, _Credential> _credentials = {};
  Object? _remembered;
  _Ledger _ledger = _Ledger();
  final _changes = StreamController<String?>.broadcast();
  Set<String> get _ids => {..._demos.map((a) => a.id), ..._credentials.keys};
  bool _enabled(String id) => !_ledger.disabled.contains(id);
  AuthSession? _active;
  bool _loaded = false;
  Future<void> _queue = Future.value();

  DateTime get _now => clock().toUtc();

  // Serialize credential mutations, including two submissions of the same link.
  Future<T> _run<T>(Future<T> Function() action, {bool local = false}) {
    final request = _queue.then((_) async {
      if (!local && !available) throw AuthFailure.unavailable;
      try {
        if (!_loaded) {
          final data = await store?.read();
          if (data != null) {
            if (data['version'] != 1 && data['version'] != 2) {
              throw const FormatException();
            }
            _credentials = (data['accounts'] as Map<String, dynamic>).map(
              (id, value) => MapEntry(id, _Credential.decode(value)),
            );
            if (_credentials.keys.any(
              (id) => !RegExp(r'^RS-[a-zA-Z0-9_-]+$').hasMatch(id),
            )) {
              throw const FormatException();
            }
            _ledger = data['version'] == 2
                ? _Ledger.read(data['access'], _ids)
                : _Ledger();
            _remembered = data['session'];
            if (data['version'] == 1 && _remembered is Map) {
              final marker = _remembered as Map;
              if (marker['id'] is String &&
                  marker['start'] is String &&
                  marker['expires'] is String) {
                final start = DateTime.tryParse(marker['start'])?.toUtc();
                final end = DateTime.tryParse(marker['expires'])?.toUtc();
                if (_ids.contains(marker['id']) &&
                    start != null &&
                    end == start.add(rememberDuration)) {
                  final login = _ledger.issue(marker['id'], start, end!);
                  _remembered = {'id': login.user, 'number': login.number};
                }
              }
            }
          }
          if (data == null) {
            // A second simulated desktop for the operator makes revocation
            // demonstrable even before anyone else signs in locally.
            final start = _now.subtract(const Duration(hours: 1));
            _ledger.issue(_demos.last.id, start, start.add(sessionDuration));
          }
          _loaded = true;
        }
        return await action();
      } on AccessFailure {
        rethrow;
      } on AuthFailure {
        rethrow;
      } catch (_) {
        throw AuthFailure.unavailable;
      }
    });
    _queue = request.then<void>((_) {}, onError: (Object _) {});
    return request;
  }

  Future<void> _save(
    Map<String, _Credential> accounts,
    Object? session, {
    _Ledger? draft,
  }) async {
    final ledger = draft ?? _ledger;
    if (session is Map &&
        session['number'] is int &&
        ledger.lookup(session['number'])?.end != null) {
      session = null;
    }
    await store?.write({
      'version': 2,
      'access': ledger.toJson(),
      'accounts': accounts.map((id, entry) => MapEntry(id, entry.toJson())),
      'session': ?session,
    });
    _ledger = ledger;
    _credentials = accounts;
    _remembered = session;
  }

  Future<String> _hash(String password, String salt) async {
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: base64Url.decode(salt));
    return base64Encode(await key.extractBytes());
  }

  Future<bool> _matches(String id, String password) async {
    final entry = _credentials[id];
    if (entry == null) {
      return _demos.any((demo) => demo.id == id) && password == demoPassword;
    }
    return await _hash(password, entry.salt) == entry.hash;
  }

  Future<_Credential> _credential(String password, DateTime created) async {
    if (!PasswordPolicy.accepts(password)) throw AuthFailure.password;
    final salt = _randomId();
    final hash = await _hash(password, salt);
    return _Credential(created, _now, salt, hash);
  }

  String _address(String input) {
    final email = input.trim().toLowerCase();
    if (!validEmail(email)) throw AuthFailure.email;
    return email;
  }

  Future<({Account account, String email, ProfileRecord profile})?> _identity(
    String id,
  ) async {
    final demo = _demos.where((a) => a.id == id).firstOrNull;
    final entry = _credentials[id];
    if (demo == null && entry == null) return null;
    ProfileRecord? record;
    try {
      record = await profiles.read(id);
    } on FormatException {
      if (demo == null) return null;
    }
    if (record == null && demo == null) return null;
    final profile =
        record ?? const SimulatedAccountSource().initialProfile(demo!, _now);
    final info = profile.info;
    final role = _ledger.role(id);
    final account = Account(
      id: id,
      owner: (name: info.fullName, role: role.label),
      workspace: 'RoomSense Lab',
      created: demo?.created ?? entry!.created,
      active: _enabled(id),
      permissions: role.summary(_ledger.rights(role)),
    );
    return (
      account: account,
      email: info.email.toLowerCase(),
      profile: profile,
    );
  }

  Future<Account?> _find(String email) async {
    for (final id in _ids) {
      final identity = await _identity(id);
      if (identity?.email == email) return identity!.account;
    }
    return null;
  }

  // Only offer the public presets while they still work. Never publish
  // a replacement email or password in the signed-out interface.
  Future<List<String>> demoAccounts() => _run(() async {
    final result = <String>[];
    for (final (index, demo) in _demos.indexed) {
      if (_credentials.containsKey(demo.id) || !_enabled(demo.id)) continue;
      final identity = await _identity(demo.id);
      if (identity?.email == _presets[index]) result.add(_presets[index]);
    }
    return result;
  }, local: true);

  String demoRole(String address) =>
      _ledger.role(_demos[_presets.indexOf(address)].id).label;

  @override
  Future<void> checkEmail(String email, {required String accountId}) =>
      _run(() async {
        final other = await _find(_address(email));
        if (other != null && other.id != accountId) throw AuthFailure.duplicate;
      });

  @override
  Future<void> register({
    required String first,
    required String last,
    required String email,
    required String password,
  }) => _run(() async {
    final address = _address(email);
    if (await _find(address) != null) throw AuthFailure.duplicate;
    final id = 'RS-${_randomId()}';
    final PersonalInfo info = (
      first: first.trim(),
      last: last.trim(),
      email: address,
      username: 'user-${id.substring(3, 11)}',
      bio: '',
      photo: null,
    );
    if (info.errors.isNotEmpty) throw ArgumentError('Invalid account details');
    final credential = await _credential(password, _now);
    await profiles.write(
      id,
      ProfileRecord(
        info,
        const [],
      ).record(ProfileEvent.password, credential.changed),
    );
    final draft = _ledger.copy()
      ..events.add(
        AccessEvent(
          _now,
          AuditAction.registered,
          id,
          target: id,
          role: AppRole.viewer,
        ),
      );
    await _save({..._credentials, id: credential}, _remembered, draft: draft);
    _changes.add(null);
  });

  @override
  Future<AuthSession> signIn(
    String email,
    String password, {
    required bool remember,
  }) => _run(() async {
    final account = await _find(_address(email));
    if (account == null || !await _matches(account.id, password)) {
      throw AuthFailure.credentials;
    }
    if (!account.active) throw AuthFailure.deactivated;
    final now = _now;
    final draft = _ledger.copy();
    final login = draft.issue(
      account.id,
      now,
      now.add(remember ? rememberDuration : sessionDuration),
    );
    await _save(
      _credentials,
      remember ? {'id': account.id, 'number': login.number} : null,
      draft: draft,
    );
    _changes.add(null);
    return _grant(account, login);
  });

  AuthSession _grant(Account account, LoginRecord login) =>
      _active = AuthSession(
        account,
        login.expires,
        _credentials[account.id]?.changed,
        access: _Access(this, login.user, login.number),
        started: login.created,
      );

  @override
  Future<AuthSession?> restore() => _run(() async {
    if (slowRestore) await Future<void>.delayed(const Duration(seconds: 2));
    final marker = _remembered;
    if (marker == null) return null;
    if (marker is Map && marker['number'] is int) {
      final login = _ledger.lookup(marker['number']);
      if (login != null &&
          marker['id'] == login.user &&
          login.end == null &&
          login.expires == login.created.add(rememberDuration) &&
          !login.created.isAfter(_now) &&
          !(_credentials[login.user]?.changed.isAfter(login.created) ??
              false)) {
        if (!_now.isBefore(login.expires)) {
          await _save(_credentials, null);
          throw AuthFailure.expired;
        }
        final identity = await _identity(login.user);
        if (identity != null && identity.account.active) {
          final draft = _ledger.copy();
          draft.sessions[draft.sessions.indexOf(login)] = login.update(_now);
          await _save(_credentials, marker, draft: draft);
          return _grant(identity.account, login);
        }
      }
    }
    await _save(_credentials, null);
    throw AuthFailure.invalidSession;
  });

  @override
  Future<void> signOut() => _signOut(_active?.access);
  Future<void> _signOut(
    SessionAccess? session, {
    ProfileStore? activityStore,
  }) => _run(() async {
    final draft = _ledger.copy();
    final now = _now;
    final closed =
        session != null &&
        draft.close(
          session.user,
          now,
          number: session.number,
          state: LoginState.signedOut,
        );
    final marker = _remembered;
    final keep =
        marker is Map && session != null && marker['number'] != session.number;
    await _save(_credentials, keep ? marker : null, draft: draft);
    if (_active?.access?.number == session?.number) _active = null;
    if (!closed) return;
    _changes.add(null);
    // Append to the latest shared profile inside the mutation queue. A stale
    // desktop must never restore old sign-in details during logout.
    try {
      final login = draft.lookup(session.number)!;
      final target = activityStore is SlowProfileStore
          ? activityStore.store
          : activityStore ?? profiles;
      var data =
          await target.read(session.user) ??
          (await _identity(session.user))?.profile;
      if (data == null) return;
      final last = data.latest(ProfileEvent.login);
      if (last == null || last.isBefore(login.created)) {
        data = data.record(ProfileEvent.login, login.created);
      }
      await target.write(session.user, data.record(ProfileEvent.logout, now));
    } catch (_) {
      // The session has ended even when activity storage is unavailable.
    }
  }, local: true);

  @override
  Future<RecoveryRequest> requestRecovery(String email) => _run(() async {
    final address = _address(email);
    final now = _now;
    final previous = _links.values
        .where((l) => l.email == address && !l.administrative)
        .lastOrNull;
    if (previous != null && now.isBefore(previous.sent.add(resendDelay))) {
      throw AuthFailure.cooldown;
    }
    final account = await _find(address);
    return _send(address, account?.active == true ? account!.id : null);
  });

  RecoveryRequest _send(
    String address,
    String? id, {
    bool administrative = false,
  }) {
    final now = _now;
    final link = _randomId();
    // Even an unknown address gets the same demo inbox and reset experience.
    _links[link] = _Link(address, id, now, administrative);
    if (_links.length > 100) _links.remove(_links.keys.first);
    return (
      resendAt: now.add(resendDelay),
      demoLink: administrative ? null : link,
    );
  }

  _Link _validLink(String link) {
    final item = _links[link];
    if (item == null) throw AuthFailure.invalidLink;
    if (item.used) throw AuthFailure.usedLink;
    if (!_now.isBefore(item.sent.add(linkDuration))) {
      throw AuthFailure.expiredLink;
    }
    if (_links.values.any(
      (other) => other.email == item.email && other.sent.isAfter(item.sent),
    )) {
      throw AuthFailure.invalidLink;
    }
    return item;
  }

  @override
  Future<void> validateLink(String link) => _run(() async {
    _validLink(link);
  });

  @override
  Future<void> resetPassword(String link, String password) => _run(() async {
    final item = _validLink(link);
    final account = await _find(item.email);
    final credential = await _credential(password, account?.created ?? _now);
    _validLink(link);
    if (account != null && account.active && account.id == item.accountId) {
      await _replace(account, credential, revoke: true);
    }
    item.used = true;
  });

  Future<void> _replace(
    Account account,
    _Credential next, {
    required bool revoke,
    int? keep,
  }) async {
    final id = account.id;
    if (slowRestore) await Future<void>.delayed(const Duration(seconds: 2));
    final marker = _remembered;
    final belongs = marker is Map && marker['id'] == id;
    final draft = _ledger.copy()..close(id, _now, except: revoke ? null : keep);
    await _save(
      {..._credentials, id: next},
      belongs ? null : marker,
      draft: draft,
    );
    _changes.add(null);
    if (revoke && _active?.account.id == id) _active = null;
    for (final item in _links.values.where((item) => item.accountId == id)) {
      item.used = true;
    }
  }

  @override
  Future<void> changePassword(String current, String password) =>
      _change(_active?.access, current, password);
  Future<void> _change(
    SessionAccess? session,
    String current,
    String password,
  ) => _run(() async {
    if (session == null || session.invalid != null) {
      throw AuthFailure.invalidSession;
    }
    if (!session.allows(Permission.profile)) throw AuthFailure.expired;
    if (!await _matches(session.user, current)) {
      throw AuthFailure.currentPassword;
    }
    if (current == password) throw AuthFailure.samePassword;
    final account = (await _identity(session.user))!.account;
    final next = await _credential(password, account.created);
    if (!session.allows(Permission.profile)) throw AuthFailure.expired;
    await _replace(account, next, revoke: false, keep: session.number);
  });
}

/// Delay only the editable profile read. Authentication checks and writes
/// continue to use the original store, including in the slow-start demo.
class SlowProfileStore implements ProfileStore {
  SlowProfileStore(this.store);
  final ProfileStore store;

  @override
  Future<ProfileRecord?> read(String accountId) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    return store.read(accountId);
  }

  @override
  Future<void> write(String accountId, ProfileRecord data) =>
      store.write(accountId, data);
}
