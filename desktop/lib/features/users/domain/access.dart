import 'account.dart';

enum Permission {
  overview('View the dashboard'),
  live('View live measurements'),
  history('View measurement history'),
  export('Export measurement data'),
  rooms('View rooms'),
  create('Create rooms'),
  edit('Edit rooms'),
  archive('Archive rooms'),
  thresholds('Manage environmental thresholds'),
  devices('View device inventory'),
  manageDevices('Register, deactivate and reactivate devices'),
  assign('Assign devices to rooms'),
  alerts('View alerts and notifications'),
  acknowledge('Acknowledge personal alerts'),
  rules('Manage alert rules'),
  health('View infrastructure and run diagnostics'),
  preferences('Change personal preferences'),
  profile('Manage your own profile'),
  system('Configure connections and simulations'),
  users('Manage users and sessions'),
  roles('Manage roles and permissions');

  const Permission(this.label);
  final String label;
}

typedef PermissionCheck = bool Function(Permission right);

enum AppRole {
  administrator(
    'Administrator',
    'Full workspace access, including accounts and system settings.',
  ),
  operator(
    'Operator',
    'Monitor the building and manage day-to-day operations.',
  ),
  viewer('Viewer', 'Read environmental data and manage personal preferences.');

  const AppRole(this.label, this.description);
  final String label, description;

  static AppRole fromLabel(String label) =>
      values.singleWhere((r) => r.label == label);
  static const core = {
    Permission.overview,
    Permission.live,
    Permission.history,
    Permission.rooms,
    Permission.devices,
    Permission.alerts,
    Permission.preferences,
    Permission.profile,
  };
  Set<Permission> get configurable => switch (this) {
    administrator => const {},
    operator => const {
      Permission.export,
      Permission.create,
      Permission.edit,
      Permission.archive,
      Permission.thresholds,
      Permission.manageDevices,
      Permission.assign,
      Permission.acknowledge,
      Permission.rules,
      Permission.health,
    },
    viewer => const {Permission.acknowledge, Permission.export},
  };
  Set<Permission> get defaults => switch (this) {
    administrator => Permission.values.toSet(),
    operator => {...core, ...configurable},
    viewer => {...core, Permission.acknowledge},
  };
  bool valid(Set<Permission> rights) =>
      this != administrator &&
      rights.containsAll(core) &&
      rights.every((p) => core.contains(p) || configurable.contains(p)) &&
      (!rights.contains(Permission.assign) &&
              !rights.contains(Permission.thresholds) ||
          rights.contains(Permission.edit));

  List<String> summary(Set<Permission> rights) => [
    'View measurements and history',
    if (rights.contains(Permission.edit) && rights.contains(Permission.assign))
      'Manage rooms and devices',
    if (rights.contains(Permission.users)) 'Manage workspace access',
  ];
}

enum AccessFailure implements Exception {
  denied('You don’t have permission to do this.'),
  inactive('This account is deactivated. Contact an administrator.'),
  signedOut('You signed out.'),
  revoked('Your session was revoked. Sign in again.'),
  lastAdmin('Keep at least one active administrator.'),
  invalid('Check the account details and try again.'),
  missing('This account is unavailable. Refresh and try again.'),
  ended('This session has already ended.'),
  protectedRole('Administrator permissions are protected.'),
  invalidPolicy(
    'Editing rooms is required for device assignments and thresholds.',
  );

  const AccessFailure(this.message);
  final String message;
}

enum AuditAction {
  registered('Account registered'),
  created('Account created'),
  edited('Account details edited'),
  activated('Account activated'),
  deactivated('Account deactivated'),
  assigned('Role changed'),
  configured('Permissions changed'),
  recovered('Password recovery requested'),
  revoked('Session revoked'),
  revokedAll('All sessions revoked');

  const AuditAction(this.label);
  final String label;
}

class AccessEvent {
  const AccessEvent(
    this.at,
    this.action,
    this.actor, {
    this.target,
    this.role,
    this.before,
    this.sessionNumber,
    this.permissions = const {},
  });
  final DateTime at;
  final AuditAction action;
  final String actor;
  final String? target;
  final AppRole? role, before;
  final int? sessionNumber;
  final Set<Permission> permissions;
}

enum LoginState {
  active('Active session'),
  expired('Expired'),
  revoked('Revoked'),
  signedOut('Signed-out session');

  const LoginState(this.label);
  final String label;
}

/// A display reference and timestamps only. The number cannot authenticate a user.
class LoginRecord {
  const LoginRecord(
    this.number,
    this.user,
    this.created,
    this.expires,
    this.last, {
    this.end,
  });
  final int number;
  final String user;
  final DateTime created, expires, last;
  final LoginState? end;
  LoginState state(DateTime now) =>
      end ?? (now.isBefore(expires) ? LoginState.active : LoginState.expired);
  LoginRecord update(DateTime time, [LoginState? reason]) =>
      LoginRecord(number, user, created, expires, time, end: reason);
}

class Member {
  const Member(this.account, this.profile, this.lastLogin);
  final Account account;
  final ProfileRecord profile;
  final DateTime? lastLogin;
  AppRole get role => AppRole.fromLabel(account.owner.role);
  String get id => account.id;
  PersonalInfo get info => profile.info;
  bool get active => account.active;
}

class DirectoryReport {
  const DirectoryReport(
    this.members,
    this.roles,
    this.sessions,
    this.events,
    this.time,
  );
  final Map<String, Member> members;
  final Map<AppRole, Set<Permission>> roles;
  final List<LoginRecord> sessions;
  final List<AccessEvent> events;
  final DateTime time;
  Iterable<Member> assigned(AppRole role) =>
      members.values.where((m) => m.role == role);
  Iterable<LoginRecord> active([String? user]) => sessions.where(
    (s) =>
        (user == null || s.user == user) && s.state(time) == LoginState.active,
  );
}

/// Operations are bound to an issued session. No caller-supplied actor or
/// privilege fields are accepted from the editor or personal profile.
abstract interface class SessionAccess {
  String get user;
  int get number;
  bool allows(Permission permission);
  Set<Permission> get rights;
  Stream<String?> get changes;
  AccessFailure? get invalid;
  List<LoginRecord> get personalSessions;
  Future<void> signOut({ProfileStore? activityStore});
  Future<void> changePassword(String current, String password);
  Future<void> saveProfile(ProfileStore store, ProfileRecord data);
  Future<Account> current();
  Future<DirectoryReport> directory();
  Future<void> createUser(PersonalInfo info, AppRole role);
  Future<void> editUser(String user, PersonalInfo info);
  Future<void> setActive(String user, bool value);
  Future<void> assignRole(String user, AppRole role);
  Future<void> configureRole(AppRole role, Set<Permission> permissions);
  Future<void> revoke(String user, {int? session});
  Future<void> recover(String user);
}
