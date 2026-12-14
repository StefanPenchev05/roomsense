part of 'simulated_authentication.dart';

/// Part of the authentication archive. Only account IDs refer to the profile
/// store. A draft is published after the whole archive has been written.
class _Ledger {
  _Ledger();
  final assigned = <String, AppRole>{};
  final disabled = <String>{};
  final policies = <AppRole, Set<Permission>>{};
  final sessions = <LoginRecord>[];
  final events = <AccessEvent>[];

  _Ledger copy() => _Ledger()
    ..assigned.addAll(assigned)
    ..disabled.addAll(disabled)
    ..policies.addAll(policies)
    ..sessions.addAll(sessions)
    ..events.addAll(events);

  AppRole role(String id) =>
      assigned[id] ??
      (id == demoAdministrator.id
          ? AppRole.administrator
          : id == _demos.last.id
          ? AppRole.operator
          : AppRole.viewer);
  Set<Permission> rights(AppRole role) =>
      Set.unmodifiable(policies[role] ?? role.defaults);
  LoginRecord? lookup(int number) =>
      sessions.where((s) => s.number == number).firstOrNull;
  LoginRecord issue(String id, DateTime now, DateTime expires) {
    final s = LoginRecord(
      (sessions.lastOrNull?.number ?? 0) + 1,
      id,
      now,
      expires,
      now,
    );
    sessions.add(s);
    return s;
  }

  bool close(
    String user,
    DateTime time, {
    int? number,
    int? except,
    LoginState state = LoginState.revoked,
  }) {
    var changed = false;
    for (final (i, s) in sessions.indexed) {
      if (s.user == user &&
          (number == null || s.number == number) &&
          s.number != except &&
          s.state(time) == LoginState.active) {
        sessions[i] = s.update(time, state);
        changed = true;
      }
    }
    return changed;
  }

  Map<String, Object> toJson() => {
    'roles': assigned.map((id, r) => MapEntry(id, r.name)),
    'disabled': disabled.toList(),
    'policies': policies.map(
      (role, rights) => MapEntry(role.name, [for (final p in rights) p.name]),
    ),
    'logins': [
      for (final s in sessions)
        {
          'number': s.number,
          'user': s.user,
          'start': s.created.toIso8601String(),
          'expires': s.expires.toIso8601String(),
          'last': s.last.toIso8601String(),
          'end': ?s.end?.name,
        },
    ],
    'events': [
      for (final e in events)
        {
          'at': e.at.toIso8601String(),
          'action': e.action.name,
          'actor': e.actor,
          'target': ?e.target,
          'role': ?e.role?.name,
          'before': ?e.before?.name,
          'sessionNumber': ?e.sessionNumber,
          'rights': [for (final p in e.permissions) p.name],
        },
    ],
  };

  factory _Ledger.read(Map data, Set<String> ids) {
    final next = _Ledger();
    String known(String id) {
      if (!ids.contains(id)) throw const FormatException();
      return id;
    }

    Set<Permission> permissions(List values) => Set.unmodifiable(<Permission>{
      for (final key in values) Permission.values.byName(key),
    });
    DateTime date(String value) => DateTime.parse(value).toUtc();
    for (final entry in (data['roles'] as Map).entries) {
      next.assigned[known(entry.key)] = AppRole.values.byName(entry.value);
    }
    for (final id in data['disabled'] as List) {
      next.disabled.add(known(id));
    }
    if (!ids.any(
      (id) =>
          !next.disabled.contains(id) && next.role(id) == AppRole.administrator,
    )) {
      throw const FormatException();
    }
    for (final e in (data['policies'] as Map).entries) {
      final role = AppRole.values.byName(e.key);
      final rights = permissions(e.value);
      if (!role.valid(rights)) throw const FormatException();
      next.policies[role] = rights;
    }
    for (final e in data['logins'] as List) {
      final s = LoginRecord(
        e['number'],
        known(e['user']),
        date(e['start']),
        date(e['expires']),
        date(e['last']),
        end: e['end'] == null ? null : LoginState.values.byName(e['end']),
      );
      if (s.number <= (next.sessions.lastOrNull?.number ?? 0) ||
          s.last.isBefore(s.created) ||
          s.last.isAfter(s.expires) ||
          s.end == LoginState.active ||
          ![
            SimulatedAuthentication.sessionDuration,
            SimulatedAuthentication.rememberDuration,
          ].contains(s.expires.difference(s.created))) {
        throw const FormatException();
      }
      next.sessions.add(s);
    }
    for (final e in data['events'] as List) {
      final action = AuditAction.values.byName(e['action']);
      final target = e['target'] == null ? null : known(e['target']);
      final role = e['role'] == null ? null : AppRole.values.byName(e['role']);
      if (action == AuditAction.configured
          ? role == null || target != null
          : target == null) {
        throw const FormatException();
      }
      final int? number = e['sessionNumber'];
      if (number != null &&
          (action != AuditAction.revoked ||
              next.lookup(number)?.user != target)) {
        throw const FormatException();
      }
      next.events.add(
        AccessEvent(
          date(e['at']),
          action,
          known(e['actor']),
          target: target,
          sessionNumber: number,
          role: role,
          before: e['before'] == null
              ? null
              : AppRole.values.byName(e['before']),
          permissions: permissions(e['rights']),
        ),
      );
    }
    return next;
  }
}
