part of 'simulated_authentication.dart';

/// Shares the sign-in mutation queue. Authorisation is evaluated *inside* the
/// queue so a revoked grant cannot commit queued edits.
class _Access implements SessionAccess {
  _Access(this._auth, this.user, this.number);
  final SimulatedAuthentication _auth;
  @override
  final String user;
  @override
  final int number;
  _Ledger get _ledger => _auth._ledger;
  DateTime get _now => _auth._now;
  LoginRecord? get _login => _ledger.lookup(number);
  @override
  Stream<String?> get changes => _auth._changes.stream;
  @override
  AccessFailure? get invalid {
    if (!_auth._enabled(user)) return AccessFailure.inactive;
    final session = _login;
    if (session?.end == LoginState.signedOut) return AccessFailure.signedOut;
    if (session == null || session.user != user || session.end != null) {
      return AccessFailure.revoked;
    }
    return null;
  }

  @override
  Set<Permission> get rights =>
      invalid == null && _login!.state(_now) == LoginState.active
      ? _ledger.rights(_ledger.role(user))
      : const {};
  @override
  bool allows(Permission permission) => rights.contains(permission);
  void _require(Permission permission) {
    if (invalid != null) throw invalid!;
    if (!_now.isBefore(_login!.expires)) throw AuthFailure.expired;
    if (!allows(permission)) throw AccessFailure.denied;
  }

  @override
  List<LoginRecord> get personalSessions => !allows(Permission.profile)
      ? const []
      : List.unmodifiable(
          _ledger.sessions.reversed.where(
            (s) => s.user == user && s.state(_now) == LoginState.active,
          ),
        );
  @override
  Future<void> signOut({ProfileStore? activityStore}) =>
      _auth._signOut(this, activityStore: activityStore);
  @override
  Future<void> changePassword(String current, String password) =>
      _auth._change(this, current, password);
  @override
  Future<void> saveProfile(ProfileStore store, ProfileRecord data) =>
      _auth._run(() async {
        _require(Permission.profile);
        await _validate(data.info, user);
        _require(Permission.profile);
        await store.write(user, data);
        _auth._changes.add(null);
      });
  @override
  Future<Account> current() => _auth._run(() async {
    _require(Permission.profile);
    return (await _auth._identity(user))?.account ??
        (throw AccessFailure.missing);
  });

  @override
  Future<DirectoryReport> directory() => _auth._run(() async {
    _require(Permission.users);
    if (_auth.slowRestore) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    final entries = <String, Member>{};
    for (final id in _auth._ids) {
      final identity = await _auth._identity(id);
      if (identity == null) throw AccessFailure.missing;
      final last =
          _ledger.sessions.reversed
              .where((s) => s.user == id)
              .firstOrNull
              ?.created ??
          identity.profile.latest(ProfileEvent.login);
      entries[id] = Member(identity.account, identity.profile, last);
    }
    _require(Permission.users);
    return DirectoryReport(
      Map.unmodifiable(entries),
      Map.unmodifiable({for (final r in AppRole.values) r: _ledger.rights(r)}),
      List.unmodifiable(_ledger.sessions.reversed),
      List.unmodifiable(_ledger.events.reversed),
      _now,
    );
  });

  Future<void> _commit(
    _Ledger draft,
    AccessEvent event, {
    Map<String, _Credential>? credentials,
  }) async {
    _require(
      event.action == AuditAction.configured ||
              event.action == AuditAction.assigned
          ? Permission.roles
          : Permission.users,
    );
    draft.events.add(event);
    await _auth._save(
      credentials ?? _auth._credentials,
      _auth._remembered,
      draft: draft,
    );
    _auth._changes.add(
      event.action == AuditAction.edited || event.action == AuditAction.assigned
          ? event.target
          : null,
    );
  }

  Future<void> _validate(PersonalInfo info, [String? id]) async {
    if (info.errors.isNotEmpty) throw AccessFailure.invalid;
    final existing = await _auth._find(_auth._address(info.email));
    if (existing != null && existing.id != id) throw AuthFailure.duplicate;
  }

  @override
  Future<void> createUser(PersonalInfo info, AppRole role) => _auth._run(
    () async {
      _require(Permission.users);
      _require(Permission.roles);
      await _validate(info);
      final id = 'RS-${_randomId()}';
      final draft = _ledger.copy()..assigned[id] = role;
      // The owner sets their first password through the existing recovery
      // experience. The administrator never chooses or receives a password.
      final credential = await _auth._credential('Setup9${_randomId()}', _now);
      await _auth.profiles.write(id, ProfileRecord(info, const []));
      await _commit(
        draft,
        AccessEvent(_now, AuditAction.created, user, target: id, role: role),
        credentials: {..._auth._credentials, id: credential},
      );
    },
  );

  @override
  Future<void> editUser(String id, PersonalInfo info) => _auth._run(() async {
    _require(Permission.users);
    if (id == user) throw AccessFailure.denied;
    final identity = await _auth._identity(id);
    if (identity == null) throw AccessFailure.missing;
    final before = identity.profile;
    final next = (
      first: info.first,
      last: info.last,
      username: info.username,
      email: info.email,
      bio: before.info.bio,
      photo: before.info.photo,
    );
    await _validate(next, id);
    await _auth.profiles.write(
      id,
      before.record(ProfileEvent.updated, _now, changes: next),
    );
    try {
      await _commit(
        _ledger.copy(),
        AccessEvent(_now, AuditAction.edited, user, target: id),
      );
    } catch (_) {
      await _auth.profiles.write(id, before);
      rethrow;
    }
    if (next.email != before.info.email) _invalidateLinks(id);
  });

  void _invalidateLinks(String id) {
    for (final link in _auth._links.values.where((l) => l.accountId == id)) {
      link.used = true;
    }
  }

  void _check(_Ledger draft, String id) {
    if (!_auth._ids.contains(id)) throw AccessFailure.missing;
    if (!_auth._ids.any(
      (i) =>
          !draft.disabled.contains(i) && draft.role(i) == AppRole.administrator,
    )) {
      throw AccessFailure.lastAdmin;
    }
  }

  @override
  Future<void> setActive(String id, bool value) => _auth._run(() async {
    _require(Permission.users);
    final draft = _ledger.copy();
    if (value) {
      draft.disabled.remove(id);
    } else {
      draft.disabled.add(id);
      draft.close(id, _now);
    }
    _check(draft, id);
    if (_auth._enabled(id) == value) return;
    await _commit(
      draft,
      AccessEvent(
        _now,
        value ? AuditAction.activated : AuditAction.deactivated,
        user,
        target: id,
      ),
    );
    if (!value) _invalidateLinks(id);
  });

  @override
  Future<void> assignRole(String id, AppRole role) => _auth._run(() async {
    _require(Permission.roles);
    final draft = _ledger.copy()..assigned[id] = role;
    _check(draft, id);
    final previous = _ledger.role(id);
    if (previous == role) return;
    await _commit(
      draft,
      AccessEvent(
        _now,
        AuditAction.assigned,
        user,
        target: id,
        role: role,
        before: previous,
      ),
    );
  });

  @override
  Future<void> configureRole(AppRole role, Set<Permission> permissions) =>
      _auth._run(() async {
        _require(Permission.roles);
        if (role == AppRole.administrator) throw AccessFailure.protectedRole;
        if (!role.valid(permissions)) throw AccessFailure.invalidPolicy;
        final rights = Set<Permission>.unmodifiable(permissions);
        final draft = _ledger.copy()..policies[role] = rights;
        await _commit(
          draft,
          AccessEvent(
            _now,
            AuditAction.configured,
            user,
            role: role,
            permissions: rights,
          ),
        );
      });

  @override
  Future<void> revoke(String id, {int? session}) => _auth._run(() async {
    _require(Permission.users);
    final draft = _ledger.copy();
    if (!draft.close(id, _now, number: session)) throw AccessFailure.ended;
    await _commit(
      draft,
      AccessEvent(
        _now,
        session == null ? AuditAction.revokedAll : AuditAction.revoked,
        user,
        target: id,
        sessionNumber: session,
      ),
    );
  });

  @override
  Future<void> recover(String id) => _auth._run(() async {
    _require(Permission.users);
    final identity = await _auth._identity(id);
    if (identity == null) throw AccessFailure.missing;
    if (!identity.account.active) throw AccessFailure.inactive;
    await _commit(
      _ledger.copy(),
      AccessEvent(_now, AuditAction.recovered, user, target: id),
    );
    _auth._send(identity.email, id, administrative: true);
  });
}
