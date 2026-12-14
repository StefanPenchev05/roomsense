import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/system_health/presentation/system_health_page.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';
import 'package:roomsense/features/users/presentation/users_page.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/features/users/presentation/auth/access_page.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> open(WidgetTester t, Section section) async {
  t.state<DesktopShellState>(find.byType(DesktopShell)).selectSection(section);
  await t.pumpAndSettle();
}

Future<void> tab(WidgetTester t, AccessTab tab) =>
    tap(t, find.byKey(ValueKey(tab)));
void main() {
  late SimulatedAuthentication auth;
  late SettingsController settings;
  late SessionAccess admin, user;
  Future<void> start(WidgetTester t, {String? email, bool slow = false}) async {
    auth = SimulatedAuthentication(iterations: 2, slowRestore: slow);
    admin = (await auth.signIn(
      demoEmails.first,
      demoPassword,
      remember: true,
    )).access!;
    user = email == null
        ? admin
        : (await auth.signIn(email, demoPassword, remember: true)).access!;
    settings = SettingsController();
    addTearDown(settings.dispose);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1400, 1050);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RoomSenseApp(
        authentication: auth,
        profileStore: auth.profiles,
        settings: settings,
        overviewRepository: SimulatedTelemetryRepository(),
      ),
    );
    await t.pump();
    if (slow) await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
  }

  testWidgets(
    'viewer routes and operation checks protect the workspace including named destinations',
    (t) async {
      await start(t, email: demoEmails.last);
      expect(find.text('Users & access'), findsNothing);
      expect(find.text('System health'), findsNothing);
      expect(find.byTooltip('Simulation scenarios'), findsNothing);
      await tap(t, find.text('Search'));
      expect(find.text('Users & access'), findsNothing);
      expect(find.text('System health'), findsNothing);
      Navigator.of(t.element(find.byType(TextField))).pop();
      await t.pumpAndSettle();
      Navigator.of(t.element(find.byType(DesktopShell))).pushNamed('/users');
      await t.pumpAndSettle();
      expect(find.byType(AccessDenied), findsOneWidget);
      expect(find.byType(UsersPage), findsNothing);
      await open(t, Section.health);
      expect(find.byType(SystemHealthPage), findsNothing);
      expect(find.text('Access denied'), findsOneWidget);
      await open(t, Section.rooms);
      final room = RoomScope.of(t.element(find.byWidget(Section.rooms.page)));
      await expectLater(
        room.service!.save(
          id: 'room-1',
          info: null,
          devices: {},
          observed: DateTime.now(),
        ),
        throwsA(AccessFailure.denied),
      );
      await open(t, Section.analytics);
      final analytics = AnalyticsScope.of(
        t.element(find.byWidget(Section.analytics.page)),
      );
      expect(find.text('Export CSV'), findsNothing);
      await expectLater(
        analytics.save(analytics.report!),
        throwsA(AccessFailure.denied),
      );
      await open(t, Section.alerts);
      final alerts = AlertScope.of(
        t.element(find.byWidget(Section.alerts.page)),
      ).model;
      expect(find.byKey(const ValueKey(AlertTab.rules)), findsNothing);
      expect(await alerts.setRules(alerts.book.rules), isFalse);
      await open(t, Section.settings);
      expect(
        find.byKey(const ValueKey(SettingsGroup.connection)),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey(SettingsGroup.appearance)),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'live role and permission updates rebuild navigation, dismiss stale dialogs and refresh profile',
    (t) async {
      await start(t, email: demoEmails.last);
      await tap(t, find.text('Search'));
      await admin.assignRole(user.user, AppRole.operator);
      await t.pumpAndSettle();
      expect(find.text('Operator'), findsOneWidget);
      expect(find.text('System health'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await open(t, Section.analytics);
      expect(find.text('Export CSV'), findsOneWidget);
      await admin.configureRole(AppRole.operator, {...AppRole.core});
      await t.pumpAndSettle();
      expect(find.text('System health'), findsNothing);
      await open(t, Section.analytics);
      expect(find.text('Export CSV'), findsNothing);
      await admin.editUser(user.user, (
        first: 'Jess',
        last: 'Ng',
        username: 'jess',
        email: 'jess@example.org',
        bio: '',
        photo: null,
      ));
      await t.pumpAndSettle();
      expect(find.text('Jess Ng'), findsOneWidget);
      t.state<DesktopShellState>(find.byType(DesktopShell)).showProfile();
      await t.pumpAndSettle();
      expect(find.text('jess@example.org'), findsOneWidget);
      await tap(t, find.text('View permissions'));
      expect(find.text('View the dashboard'), findsOneWidget);
      expect(find.text('Manage users and sessions'), findsNothing);
    },
  );
  for (final deactivate in [false, true]) {
    testWidgets(
      '${deactivate ? "deactivation" : "revocation"} closes a running session and any protected dialog',
      (t) async {
        await start(t, email: demoEmails.last);
        await tap(t, find.text('Search'));
        if (deactivate) {
          await admin.setActive(user.user, false);
        } else {
          await admin.revoke(user.user, session: user.number);
        }
        await t.pumpAndSettle();
        expect(find.byType(AccessPage), findsOneWidget);
        expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
        expect(
          find.text(
            (deactivate ? AccessFailure.inactive : AccessFailure.revoked)
                .message,
          ),
          findsOneWidget,
        );
        expect(await auth.restore(), isNull);
      },
    );
  }
  testWidgets(
    'admin creates, searches and edits a shared identity, then deactivates and restores it',
    (t) async {
      await start(t);
      await open(t, Section.users);
      await tap(t, find.text('Add user'));
      Future<void> type(String key, String text) =>
          t.enterText(find.byKey(ValueKey('admin-$key')), text);
      await type('first', 'Noah');
      await type('last', 'Silva');
      await type('username', 'noah.s');
      await type('email', demoEmails.first);
      await tap(t, find.text('Create user'));
      expect(find.text(AuthFailure.duplicate.message), findsOneWidget);
      await type('email', 'new@example.org');
      await tap(t, find.text('Create user'));
      expect(find.text('new@example.org'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'nobody');
      await t.pumpAndSettle();
      expect(find.text('No matching users'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'NOAH');
      await t.pumpAndSettle();
      await tap(t, find.text('new@example.org'));
      await tap(t, find.text('Edit account'));
      await type('first', 'Marc');
      await tap(t, find.text('Save changes'));
      expect(find.text('Marc Silva'), findsOneWidget);
      await tap(t, find.byTooltip('Assign role'));
      await tap(t, find.text('Operator').last);
      await tap(t, find.text('Change role'));
      await tap(t, find.text('Deactivate account'));
      await tap(t, find.text('Cancel'));
      await tap(t, find.text('Deactivate account'));
      await tap(t, find.text('Deactivate'));
      expect(find.text('Reactivate account'), findsOneWidget);
      expect(
        find.text('No access while this account is deactivated.'),
        findsOneWidget,
      );
      expect(find.text('View the dashboard'), findsNothing);
      await tap(t, find.text('Reactivate account'));
      await tap(t, find.text('Reactivate'));
      final entry = (await admin.directory()).members.values.singleWhere(
        (m) => m.info.first == 'Marc',
      );
      expect(entry.active, isTrue);
      expect(entry.role, AppRole.operator);
      await tab(t, AccessTab.audit);
      await t.enterText(find.byType(TextField), 'marc');
      await t.pumpAndSettle();
      expect(find.textContaining('Role changed'), findsOneWidget);
      await tap(t, find.text('Newest first'));
      expect(find.text('Oldest first'), findsOneWidget);
    },
  );
  testWidgets(
    'permissions require confirmation and the session list revokes an individual session',
    (t) async {
      await start(t);
      await open(t, Section.users);
      await tab(t, AccessTab.roles);
      expect(find.text('Protected role'), findsOneWidget);
      await tap(t, find.text('Edit permissions').last);
      await tap(t, find.byKey(const ValueKey(Permission.acknowledge)));
      await tap(t, find.text('Review changes'));
      await tap(t, find.text('Apply changes'));
      expect(
        (await admin.directory()).roles[AppRole.viewer],
        isNot(contains(Permission.acknowledge)),
      );
      await tab(t, AccessTab.sessions);
      await tap(t, find.text('Revoke').last);
      await tap(t, find.widgetWithText(FilledButton, 'Revoke'));
      expect((await admin.directory()).active(), hasLength(1));
      await tab(t, AccessTab.audit);
      expect(find.textContaining('Session revoked'), findsOneWidget);
    },
  );
  testWidgets(
    'loading is initial only and a failed refresh retains existing rows with a retry',
    (t) async {
      await start(t, slow: true);
      t
          .state<DesktopShellState>(find.byType(DesktopShell))
          .selectSection(Section.users);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(Skeleton), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Refresh users'));
      await t.pump();
      expect(find.byType(Skeleton), findsNothing);
      expect(find.text(demoEmails.last), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      auth.available = false;
      await tap(t, find.byTooltip('Refresh users'));
      expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
      expect(find.text(demoEmails.last), findsOneWidget);
      auth.available = true;
      await t.tap(find.text('Retry'));
      await t.pump();
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
    },
  );
  testWidgets(
    'compact French, dark appearance, larger type and reduced motion work on each view',
    (t) async {
      await start(t);
      settings
        ..set(Pref.size, 130)
        ..set(Pref.language, 'fr')
        ..set(Pref.theme, 'dark')
        ..set(Pref.reduceMotion, true);
      t.view.physicalSize = const Size(370, 720);
      await open(t, Section.users);
      expect(find.text('Ajouter un utilisateur'), findsOneWidget);
      await tap(t, find.text(operatorEmail));
      expect(find.text('Autorisations effectives'), findsOneWidget);
      expect(t.takeException(), isNull);
      for (final value in AccessTab.values) {
        await tab(t, value);
        expect(t.takeException(), isNull, reason: value.name);
      }
    },
  );
}
