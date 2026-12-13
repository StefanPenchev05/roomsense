import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';
import 'package:roomsense/features/users/presentation/auth/access_page.dart';
import 'package:roomsense/features/users/presentation/profile_controller.dart';

Finder field(String name) => find.byKey(ValueKey(name));
final submit = field('auth-submit');
final email = field('auth-email');
final password = field('auth-password');
const address = 'eve@example.org';
const sample = 'Demo-only123';

Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> fillPassword(WidgetTester t, String value) async {
  await t.enterText(field('new-password'), value);
  await t.enterText(field('confirm-password'), value);
}

void main() {
  late SimulatedAuthentication auth;
  late SettingsController settings;
  late DateTime now;
  Future<void> start(WidgetTester tester) async {
    now = DateTime.utc(2026, 12, 1, 12);
    auth = SimulatedAuthentication(clock: () => now, iterations: 3);
    settings = SettingsController();
    addTearDown(settings.dispose);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RoomSenseApp(
        authentication: auth,
        profileStore: auth.profiles,
        settings: settings,
        clock: () => now,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'toolbar sign-out can be cancelled or clear a remembered session',
    (t) async {
      await start(t);
      await tap(t, find.text('Demo account'));
      await tap(t, find.text('Remember me'));
      await tap(t, submit);
      await tap(t, find.text('Sign out'));
      expect(find.text('Sign out?'), findsOneWidget);
      await tap(t, find.text('Cancel'));
      expect(find.byWidget(Section.overview.page), findsOneWidget);
      expect(await auth.restore(), isNotNull);

      t.view.physicalSize = const Size(640, 620);
      settings.set(Pref.language, 'fr');
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Se déconnecter'));
      await tap(t, find.widgetWithText(FilledButton, 'Se déconnecter'));
      expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
      expect(find.byType(AccessPage), findsOneWidget);
      expect(await auth.restore(), isNull);
    },
  );

  testWidgets(
    'a protected launch route opens once after login and never replays for another user',
    (t) async {
      t.platformDispatcher.defaultRouteNameTestValue = '/profile';
      addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
      await start(t);
      expect(find.text('Sign in to open this section.'), findsOneWidget);
      expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
      await tap(t, find.text('Demo account'));
      await tap(t, submit);
      expect(find.text('Edit profile'), findsOneWidget);
      await tap(t, find.text('Sign out'));
      await tap(t, find.text('Sign out').last);
      await t.enterText(email, demoEmails.last);
      await t.enterText(password, demoPassword);
      await tap(t, submit);
      expect(find.byWidget(Section.overview.page), findsOneWidget);
      expect(find.text('Sam Lee'), findsOneWidget);
      expect(find.text('Edit profile'), findsNothing);
    },
  );

  testWidgets(
    'default simulation disables submission while creating an account',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1280, 900);
      addTearDown(t.view.reset);
      await t.pumpWidget(RoomSenseApp.simulated());
      await t.pumpAndSettle();
      await tap(t, find.text('Create account'));
      await t.enterText(field('auth-first'), 'Eve');
      await t.enterText(field('auth-last'), 'Martin');
      await t.enterText(email, address);
      await fillPassword(t, sample);
      await t.pumpAndSettle();
      await t.tap(submit);
      await t.pump();
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await t.pumpAndSettle();
      expect(
        find.text('Account created. Sign in to continue.'),
        findsOneWidget,
      );
      await t.enterText(password, sample);
      await tap(t, submit);
      expect(find.text('Eve Martin'), findsOneWidget);
    },
  );

  testWidgets(
    'a direct route waits for authentication and expiry closes a protected dialog',
    (t) async {
      await start(t);
      settings.set(Pref.automatic, false);
      expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
      Navigator.of(t.element(find.byType(AccessPage))).pushNamed('/rooms');
      await t.pumpAndSettle();
      expect(find.text('Sign in to open this section.'), findsOneWidget);
      expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
      await tap(t, submit);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      await tap(t, find.text('Demo account'));
      await tap(t, find.byTooltip('Show password'));
      expect(
        t
            .widget<TextField>(
              find.descendant(of: password, matching: find.byType(TextField)),
            )
            .obscureText,
        isFalse,
      );
      await tap(t, submit);
      expect(find.byWidget(Section.rooms.page), findsOneWidget);
      expect(find.text('Signed in successfully.'), findsOneWidget);
      await tap(t, find.text('Search'));
      expect(find.byType(TextField), findsWidgets);
      now = now.add(SimulatedAuthentication.sessionDuration);
      await t.pump(SimulatedAuthentication.sessionDuration);
      await t.pumpAndSettle();
      expect(find.text(AuthFailure.expired.message), findsOneWidget);
      expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
      expect(find.byType(Sidebar, skipOffstage: false), findsNothing);
      expect(Navigator.canPop(t.element(find.byType(AccessPage))), isFalse);
    },
  );

  testWidgets(
    'macOS keeps editing and window controls but gates workspace commands across sign-out',
    (t) async {
      await start(t);
      Iterable<String?> labels() => t
          .widget<PlatformMenuBar>(find.byType(PlatformMenuBar))
          .menus
          .expand((menu) => menu.descendants)
          .expand(
            (item) => item is PlatformMenuItemGroup ? item.members : [item],
          )
          .map((item) => item.label);
      expect(labels(), contains('Paste'));
      expect(labels(), isNot(contains('My profile')));
      expect(labels(), isNot(contains('Search Sections…')));
      await tap(t, find.text('Demo account'));
      await tap(t, submit);
      expect(labels(), contains('My profile'));
      expect(labels(), contains('Search Sections…'));
      final shell = t.element(find.byType(DesktopShell));
      Navigator.of(shell).pushNamed('/analytics');
      await t.pumpAndSettle();
      expect(t.element(find.byType(DesktopShell)), same(shell));
      expect(find.byWidget(Section.analytics.page), findsOneWidget);
      Navigator.of(shell).pushNamed('/profile');
      await t.pumpAndSettle();
      await tap(t, find.text('Sign out'));
      await tap(t, find.text('Sign out').last);
      expect(labels(), contains('Paste'));
      expect(labels(), isNot(contains('My profile')));
      expect(find.byType(DesktopShell, skipOffstage: false), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'registration validates input, creates a viewer, and sign-out isolates identities',
    (t) async {
      await start(t);
      await tap(t, find.text('Create account'));
      await t.enterText(field('auth-first'), 'Eve');
      await t.enterText(field('auth-last'), 'Martin');
      await t.enterText(email, demoEmails.first.toUpperCase());
      await t.enterText(field('new-password'), 'abc');
      await t.enterText(field('confirm-password'), 'def');
      await tap(t, submit);
      expect(find.text('Weak'), findsOneWidget);
      expect(find.text('Passwords do not match.'), findsOneWidget);
      await fillPassword(t, sample);
      await tap(t, submit);
      expect(find.text(AuthFailure.duplicate.message), findsOneWidget);
      await t.enterText(email, address);
      await tap(t, submit);
      expect(
        find.text('Account created. Sign in to continue.'),
        findsOneWidget,
      );
      await t.enterText(password, sample);
      await tap(t, find.text('Remember me'));
      await tap(t, submit);
      expect(find.text('Eve Martin'), findsOneWidget);
      expect(find.text('Viewer'), findsOneWidget);
      expect((await auth.restore())!.account.owner.name, 'Eve Martin');
      await tap(t, find.byTooltip('Account menu'));
      await tap(t, find.text('My profile').last);
      expect(find.text(address), findsOneWidget);
      await tap(t, find.text('Edit profile'));
      await t.enterText(field('profile-alias'), 'Evie');
      await t.enterText(field('profile-email'), demoEmails.last);
      await tap(t, find.text('Save changes'));
      expect(find.text(AuthFailure.duplicate.message), findsOneWidget);
      await t.enterText(field('profile-email'), 'new@example.org');
      await tap(t, find.text('Save changes'));
      expect(find.text('Profile saved'), findsOneWidget);
      expect(find.text('Evie'), findsWidgets);
      settings
        ..set(Pref.theme, 'dark')
        ..set(Pref.temperature, '°F');
      await t.pumpAndSettle();
      await tap(t, find.text('Sign out'));
      await tap(t, find.text('Sign out').last);
      expect(await auth.restore(), isNull);
      expect(find.text('Evie'), findsNothing);
      await t.enterText(email, address);
      await t.enterText(password, sample);
      await tap(t, submit);
      expect(find.text(AuthFailure.credentials.message), findsOneWidget);
      await tap(t, find.text('Demo account'));
      await tap(t, submit);
      expect(find.text('Alex Morgan'), findsOneWidget);
      expect(find.text('Evie'), findsNothing);
      final model = ProfileScope.of(t.element(find.byType(Sidebar)));
      expect(model.data!.info.email, demoEmails.first);
      expect(settings.value.get(Pref.theme), 'dark');
      expect(settings.value.get(Pref.temperature), '°F');
      await model.change(ProfileEvent.logout);
      await t.pumpAndSettle();
      await t.enterText(email, 'new@example.org');
      await t.enterText(password, sample);
      await tap(t, submit);
      expect(find.text('Evie'), findsOneWidget);
    },
  );

  testWidgets(
    'demo mailbox supports resend, invalid and used links and a working new password',
    (t) async {
      await start(t);
      await tap(t, find.byTooltip('Simulation mode'));
      await tap(t, find.text('Test invalid link'));
      expect(find.text(AuthFailure.invalidLink.message), findsOneWidget);
      await t.enterText(email, demoEmails.first);
      await tap(t, submit);
      expect(find.text('Demo email'), findsOneWidget);
      expect(find.textContaining('Resend in'), findsOneWidget);
      now = now.add(const Duration(seconds: 30));
      await t.pump(const Duration(seconds: 30));
      await tap(t, find.text('Resend link'));
      expect(find.text('Another link was requested.'), findsOneWidget);
      await tap(t, submit);
      now = now.add(const Duration(minutes: 15));
      await fillPassword(t, sample);
      await tap(t, submit);
      expect(find.text(AuthFailure.expiredLink.message), findsOneWidget);
      await tap(t, submit);
      await tap(t, submit);
      await fillPassword(t, sample);
      await tap(t, submit);
      expect(find.textContaining('Password reset complete'), findsOneWidget);
      await tap(t, find.byTooltip('Simulation mode'));
      await tap(t, find.text('Reopen last demo link'));
      expect(find.text(AuthFailure.usedLink.message), findsOneWidget);
      await tap(t, find.text('Back to sign in'));
      await t.enterText(password, demoPassword);
      await tap(t, submit);
      expect(find.text(AuthFailure.credentials.message), findsOneWidget);
      await t.enterText(password, sample);
      await tap(t, submit);
      expect(find.text('Alex Morgan'), findsOneWidget);
    },
  );

  testWidgets(
    'outage, recovery, appearance and French controls work before sign-in',
    (t) async {
      await start(t);
      await tap(t, find.byTooltip('Simulation mode'));
      await tap(t, find.text('Simulate service outage'));
      expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      await tap(t, find.byTooltip('Simulation mode'));
      await tap(t, find.text('Restore authentication'));
      expect(t.widget<FilledButton>(submit).onPressed, isNotNull);
      await tap(t, find.byTooltip('Appearance'));
      await tap(t, find.text('Dark'));
      await tap(t, find.byTooltip('Language'));
      await tap(t, find.text('Français'));
      expect(settings.value.get(Pref.theme), 'dark');
      expect(settings.value.get(Pref.language), 'fr');
      expect(find.text('Se connecter'), findsOneWidget);
      await tap(t, find.text('Mot de passe oublié ?'));
      await t.enterText(email, address);
      await tap(t, submit);
      expect(find.text('E-mail de démonstration'), findsOneWidget);
      await tap(t, submit);
      expect(find.text('Nouveau mot de passe'), findsOneWidget);
    },
  );

  testWidgets(
    'all forms adapt in place at compact, fullscreen and ultrawide sizes',
    (t) async {
      await start(t);
      settings
        ..set(Pref.size, 130)
        ..set(Pref.reduceMotion, true);
      Future<void> resize() async {
        final original = t.element(find.byType(AccessPage));
        for (final (pixels, scale) in const [
          (Size(480, 420), 1.0),
          (Size(1280, 800), 2.0),
          (Size(3456, 2104), 2.0),
          (Size(1920, 1080), 1.0),
          (Size(3440, 1440), 1.0),
          (Size(3840, 2160), 1.5),
          (Size(1280, 900), 1.0),
        ]) {
          t.view.physicalSize = pixels;
          t.view.devicePixelRatio = scale;
          settings
            ..set(Pref.theme, scale == 1 ? 'dark' : 'light')
            ..set(Pref.language, 'fr');
          await t.pumpAndSettle();
          expect(t.element(find.byType(AccessPage)), same(original));
          expect(t.getSize(find.byType(Scaffold)), pixels / scale);
          await t.ensureVisible(submit);
          await t.pumpAndSettle();
          expect(submit.hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
        }
        settings.set(Pref.language, 'en');
        await t.pumpAndSettle();
      }

      await resize();
      await tap(t, find.text('Create account'));
      await t.enterText(field('auth-first'), 'Zoë');
      await resize();
      expect(find.text('Zoë'), findsOneWidget);
      await tap(t, find.text('Back to sign in'));
      await tap(t, find.text('Forgot password?'));
      await resize();
      await t.enterText(email, address);
      await tap(t, submit);
      await resize();
      await tap(t, submit);
      await resize();
    },
  );
}
