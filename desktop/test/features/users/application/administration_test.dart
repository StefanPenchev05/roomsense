import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/settings/infrastructure/local_preferences.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/application/directory_query.dart';
import 'package:roomsense/features/users/domain/account.dart';
import 'package:roomsense/features/users/domain/access.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/local_auth_store.dart';
import 'package:roomsense/features/users/infrastructure/local_profile_store.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

void main() {
  late Directory temp;
  late DateTime now;
  late SimulatedAuthentication auth;
  late SessionAccess admin;
  late String sam;
  Future<Directory> location() async => temp;
  SimulatedAuthentication open() => SimulatedAuthentication(
    clock: () => now,
    iterations: 2,
    profiles: LocalProfileStore(directory: location),
    store: LocalAuthStore(directory: location),
  );
  Future<SessionAccess> signIn(String email, {bool remember = false}) async =>
      (await auth.signIn(email, demoPassword, remember: remember)).access!;
  PersonalInfo person(String email) => (
    first: 'Inès',
    last: 'Nguyen',
    username: 'ines.n',
    email: email,
    bio: '',
    photo: null,
  );
  const address = 'ines@example.org';
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('roomsense-directory');
    now = DateTime.utc(2026, 12, 14, 10);
    auth = open();
    admin = await signIn(demoEmails.first, remember: true);
    sam = (await admin.directory()).assigned(AppRole.viewer).single.id;
  });
  tearDown(() => temp.delete(recursive: true));

  test('registration and admin creation share identities, validation and password recovery', () async {
    await auth.register(
      first: 'New',
      last: 'Test',
      email: 'new@example.org',
      password: 'Example42',
    );
    final data = await admin.directory();
    expect(data.members.length, 4);
    expect(
      selectMembers(data, query: 'new@example.org').single.role,
      AppRole.viewer,
    );
    await expectLater(
      admin.createUser(person('NEW@example.org'), AppRole.operator),
      throwsA(AuthFailure.duplicate),
    );
    await expectLater(
      admin.createUser(person('broken'), AppRole.viewer),
      throwsA(AccessFailure.invalid),
    );
    await admin.createUser(person(address), AppRole.operator);
    final m = selectMembers(
      await admin.directory(),
      query: 'INÈS',
      role: AppRole.operator,
    ).single;
    expect(m.lastLogin, isNull);
    await admin.recover(m.id);
    final link = (await auth.requestRecovery(address)).demoLink!;
    await auth.resetPassword(link, 'NewPass44');
    final grant = await auth.signIn(address, 'NewPass44', remember: false);
    expect(grant.account.id, m.id);
    expect(grant.allows(Permission.edit), isTrue);
    expect(grant.allows(Permission.users), isFalse);
    final archive = (await LocalAuthStore(directory: location).read())!;
    final audit = jsonEncode(archive['access']['events']);
    for (final value in [address, link, 'NewPass44', 'salt', 'hash', 'token']) {
      expect(audit, isNot(contains(value)));
    }
  });
  test('admin edits preserve the existing profile and update the only sign-in identity', () async {
    final viewer = await signIn(demoEmails.last);
    await expectLater(
      admin.editUser(sam, person(demoEmails.first)),
      throwsA(AuthFailure.duplicate),
    );
    await admin.editUser(sam, person(address));
    expect((await viewer.current()).owner.name, 'Inès Nguyen');
    expect((await auth.profiles.read(sam))!.info.email, address);
    await expectLater(
      signIn(demoEmails.last),
      throwsA(AuthFailure.credentials),
    );
    expect((await signIn(address)).user, sam);
    expect(await auth.demoAccounts(), isNot(contains(address)));
  });
  test(
    'sign-out retains a concurrent admin edit and ends only its own session',
    () async {
      final viewer = await signIn(demoEmails.last);
      final second = await signIn(demoEmails.last, remember: true);
      final edit = admin.editUser(sam, person(address));
      final logout = viewer.signOut();
      await Future.wait([edit, logout]);
      expect(viewer.invalid, AccessFailure.signedOut);
      expect((await open().restore())!.access!.number, second.number);
      final report = await admin.directory();
      expect(report.members[sam]!.info.email, address);
      expect(
        report.members[sam]!.profile.activity.first.event,
        ProfileEvent.logout,
      );
      expect(report.active(sam).single.number, second.number);
    },
  );

  test('deactivation invalidates recovery links and sessions and never deletes history', () async {
    final viewer = await signIn(demoEmails.last, remember: true);
    final link = (await auth.requestRecovery(demoEmails.last)).demoLink!;
    await admin.setActive(sam, false);
    expect(viewer.invalid, AccessFailure.inactive);
    expect(viewer.allows(Permission.history), isFalse);
    expect(await open().restore(), isNull);
    await expectLater(
      signIn(demoEmails.last),
      throwsA(AuthFailure.deactivated),
    );
    await expectLater(
      auth.resetPassword(link, 'Replacement9'),
      throwsA(AuthFailure.usedLink),
    );
    await expectLater(admin.recover(sam), throwsA(AccessFailure.inactive));
    now = now.add(const Duration(minutes: 1));
    final inactive = (await auth.requestRecovery(demoEmails.last)).demoLink!;
    await admin.setActive(sam, true);
    await auth.resetPassword(inactive, 'Replacement9');
    expect(viewer.invalid, AccessFailure.revoked);
    expect((await signIn(demoEmails.last)).user, sam);
    final events = (await admin.directory()).events;
    expect(events.first.action, AuditAction.activated);
    expect(events.last.action, AuditAction.deactivated);
    expect(events.last.actor, admin.user);
  });
  test('last administrator is protected and queued demotions cannot remove both admins', () async {
    await expectLater(
      admin.setActive(admin.user, false),
      throwsA(AccessFailure.lastAdmin),
    );
    await expectLater(
      admin.assignRole(admin.user, AppRole.operator),
      throwsA(AccessFailure.lastAdmin),
    );
    await expectLater(
      admin.configureRole(AppRole.administrator, {}),
      throwsA(AccessFailure.protectedRole),
    );
    await admin.assignRole(sam, AppRole.administrator);
    final second = await signIn(demoEmails.last);
    final first = admin.assignRole(admin.user, AppRole.viewer);
    final later = second.setActive(sam, false);
    await first;
    await expectLater(later, throwsA(AccessFailure.lastAdmin));
    await expectLater(
      admin.assignRole(admin.user, AppRole.administrator),
      throwsA(AccessFailure.denied),
    );
    expect(second.allows(Permission.users), isTrue);
  });
  test(
    'operator and viewer cannot acquire administrative privileges',
    () async {
      for (final email in [demoEmails.last, operatorEmail]) {
        final member = await signIn(email);
        await expectLater(member.directory(), throwsA(AccessFailure.denied));
        await expectLater(
          member.setActive(admin.user, false),
          throwsA(AccessFailure.denied),
        );
        await expectLater(
          member.assignRole(member.user, AppRole.administrator),
          throwsA(AccessFailure.denied),
        );
        await expectLater(
          member.configureRole(AppRole.viewer, Permission.values.toSet()),
          throwsA(AccessFailure.denied),
        );
        await expectLater(
          member.revoke(admin.user),
          throwsA(AccessFailure.denied),
        );
        await expectLater(
          member.recover(admin.user),
          throwsA(AccessFailure.denied),
        );
        await expectLater(
          member.createUser(person(address), AppRole.administrator),
          throwsA(AccessFailure.denied),
        );
      }
      await expectLater(
        admin.configureRole(AppRole.viewer, Permission.values.toSet()),
        throwsA(AccessFailure.invalidPolicy),
      );
    },
  );
  test('role settings and disabled users survive restart and existing grants update immediately', () async {
    final viewer = await signIn(demoEmails.last);
    final op = await signIn(operatorEmail);
    await admin.assignRole(sam, AppRole.operator);
    expect(viewer.allows(Permission.create), isTrue);
    await admin.configureRole(AppRole.operator, {
      ...AppRole.core,
      Permission.edit,
    });
    expect(viewer.allows(Permission.create), isFalse);
    expect(op.allows(Permission.export), isFalse);
    await admin.setActive(op.user, false);
    auth = open();
    final restored = await signIn(demoEmails.first);
    final data = await restored.directory();
    expect(data.members[sam]!.role, AppRole.operator);
    expect(data.members[op.user]!.active, isFalse);
    expect(data.roles[AppRole.operator], {...AppRole.core, Permission.edit});
    expect(data.events.length, 3);
    expect(
      selectActivity(
        data,
        query: 'alex',
        tr: (s) => s,
        action: AuditAction.assigned,
      ).single.target,
      sam,
    );
    expect(
      selectActivity(data, newest: false, tr: (s) => s).first.before,
      AppRole.viewer,
    );
  });
  test('revocation targets just the chosen session or all sessions and blocks stale operations', () async {
    final one = await signIn(demoEmails.last);
    final two = await signIn(demoEmails.last, remember: true);
    await admin.revoke(sam, session: one.number);
    expect((await admin.directory()).events.first.sessionNumber, one.number);
    await expectLater(one.current(), throwsA(AccessFailure.revoked));
    await expectLater(
      one.changePassword(demoPassword, 'NewPass99'),
      throwsA(AuthFailure.invalidSession),
    );
    expect(one.personalSessions, isEmpty);
    expect(two.personalSessions.single.number, two.number);
    expect((await open().restore())!.access!.number, two.number);
    await admin.revoke(sam);
    expect(two.allows(Permission.profile), isFalse);
    expect(await open().restore(), isNull);
    expect((await admin.directory()).active(sam), isEmpty);
    await expectLater(admin.revoke(sam), throwsA(AccessFailure.ended));
  });
  test('expiry invalidates permission checks and administrative requests at the boundary', () async {
    now = now.add(SimulatedAuthentication.rememberDuration);
    expect(admin.allows(Permission.users), isFalse);
    await expectLater(admin.directory(), throwsA(AuthFailure.expired));
    await expectLater(
      admin.setActive(sam, false),
      throwsA(AuthFailure.expired),
    );
  });
  test('room operations validate create, archive, assignment and threshold changes independently', () async {
    final viewer = await signIn(demoEmails.last);
    final service = SimulatedTelemetryRepository(clock: () => now).management
      ..authorize = viewer.allows;
    Future<String> create() => service.save(
      info: const RoomInfo('New', RoomKind.lab),
      devices: {},
      observed: now,
    );
    await expectLater(create(), throwsA(AccessFailure.denied));
    await admin.assignRole(sam, AppRole.operator);
    final id = await create();
    await admin.configureRole(AppRole.operator, {
      ...AppRole.core,
      Permission.edit,
    });
    Future<String> edit(RoomInfo? info, Set<String> devices) =>
        service.save(id: id, info: info, devices: devices, observed: now);
    await expectLater(edit(null, {}), throwsA(AccessFailure.denied));
    await expectLater(
      edit(service.directory.entries[id], {'RS-01'}),
      throwsA(AccessFailure.denied),
    );
    await expectLater(
      edit(
        const RoomInfo(
          'New',
          RoomKind.lab,
          overrides: {Metric.temperature: (12, 18, 24, 30)},
        ),
        {},
      ),
      throwsA(AccessFailure.denied),
    );
    expect(service.log.changes.length, 1);
    await admin.revoke(sam);
    await expectLater(
      edit(service.directory.entries[id], {}),
      throwsA(AccessFailure.denied),
    );
  });
  test('invalid persisted access policies fail closed and network failures leave the report intact', () async {
    auth.available = false;
    await expectLater(admin.directory(), throwsA(AuthFailure.unavailable));
    await expectLater(
      admin.setActive(sam, false),
      throwsA(AuthFailure.unavailable),
    );
    auth.available = true;
    expect((await admin.directory()).members[sam]!.active, isTrue);
    final store = LocalAuthStore(directory: location);
    final data = (await store.read())!;
    data['access']['policies']['viewer'] = ['users'];
    await store.write(data);
    await expectLater(open().restore(), throwsA(AuthFailure.unavailable));
  });
  test(
    'version one remembers the original session with no extra role grants',
    () async {
      final store = LocalAuthStore(directory: location);
      await store.write({
        'version': 1,
        'accounts': <String, Object>{},
        'session': {
          'id': sam,
          'start': now.toIso8601String(),
          'expires': now
              .add(SimulatedAuthentication.rememberDuration)
              .toIso8601String(),
        },
      });
      final session = (await open().restore())!;
      expect(session.account.id, sam);
      expect(session.allows(Permission.roles), isFalse);
      expect((await store.read())!['version'], 2);
    },
  );
  test('personal notification delivery persists separately and system settings resist reset', () async {
    final store = LocalPreferences(directory: location);
    var settings = await SettingsController.restore(store);
    settings.selectAccount(admin.user);
    settings.set(Pref.address, 'https://room.example/api');
    settings.set(Pref.enabled, false);
    final viewer = await signIn(demoEmails.last);
    settings
      ..selectAccount(sam)
      ..authorize = viewer.allows;
    expect(settings.value.get(Pref.enabled), isTrue);
    settings.set(Pref.address, 'https://wrong.example/api');
    settings.reset();
    expect(settings.value.get(Pref.address), 'https://room.example/api');
    await settings.saved;
    settings.dispose();
    settings = await SettingsController.restore(store);
    settings.selectAccount(admin.user);
    expect(settings.value.get(Pref.enabled), isFalse);
    settings.selectAccount(sam);
    expect(settings.value.get(Pref.enabled), isTrue);
    settings.dispose();
  });
}
