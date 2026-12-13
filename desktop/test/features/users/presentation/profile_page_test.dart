import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/settings/presentation/settings_page.dart';
import 'package:roomsense/features/users/domain/account.dart';
import 'package:roomsense/features/users/presentation/profile_page.dart';

import '../../../signed_in_app.dart';

class _Store implements ProfileStore {
  ProfileRecord? saved;
  bool unavailable = false;
  @override
  Future<ProfileRecord?> read(String accountId) async {
    if (unavailable) throw StateError('offline');
    return saved;
  }

  @override
  Future<void> write(String accountId, ProfileRecord profile) async {
    if (unavailable) throw StateError('read only');
    saved = profile;
  }
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> openProfile(WidgetTester tester) async {
  await tap(tester, find.byTooltip('Account menu'));
  await tap(tester, find.text('My profile').last);
  expect(find.byType(ProfilePage), findsOneWidget);
}

Future<SettingsController> launch(
  WidgetTester tester, {
  ProfileStore? store,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1400, 1024);
  addTearDown(tester.view.reset);
  final settings = SettingsController();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    await signedInApp(settings: settings, profileStore: store),
  );
  await tester.pumpAndSettle();
  await openProfile(tester);
  return settings;
}

Finder field(String name) => find.byKey(ValueKey('profile-$name'));

void main() {
  testWidgets(
    'edits update the sidebar and Account settings, and the same alias resets in both',
    (tester) async {
      final store = _Store();
      final settings = await launch(tester, store: store);
      await tap(tester, find.text('Edit profile'));
      for (final item in {
        'first': 'Zoë',
        'last': 'Wong',
        'alias': 'Zee',
        'username': 'zoe.w',
        'email': 'zoe@example.org',
        'bio': 'Testing indoor sensors.',
      }.entries) {
        await tester.enterText(field(item.key), item.value);
      }
      await tap(tester, find.text('Save changes'));
      expect(find.text('Profile saved'), findsOneWidget);
      expect(find.text('Zee'), findsNWidgets(2));
      expect(find.text('Zoë Wong'), findsOneWidget);
      expect(find.text('@zoe.w'), findsOneWidget);
      expect(find.text('Testing indoor sensors.'), findsOneWidget);
      expect(find.text('Profile updated'), findsOneWidget);
      expect(settings.value.get(Pref.name), 'Zee');
      expect(store.saved!.info.email, 'zoe@example.org');
      await tap(
        tester,
        find.descendant(
          of: find.byType(Sidebar),
          matching: find.text('Settings'),
        ),
      );
      await tap(tester, find.byKey(const ValueKey(SettingsGroup.account)));
      final alias = tester.widget<TextField>(
        find.byKey(const ValueKey('name')),
      );
      expect(alias.controller!.text, 'Zee');
      expect(alias.decoration!.hintText, 'Zoë Wong');
      await tap(tester, find.text('My profile'));
      await tap(tester, find.byTooltip('Back'));
      expect(find.byKey(const ValueKey('name')), findsOneWidget);
      await tap(tester, find.text('Reset category'));
      await tap(tester, find.text('Reset'));
      await tap(tester, find.text('My profile'));
      expect(find.text('Zee'), findsNothing);
      expect(find.text('Zoë Wong'), findsNWidgets(3));
      await tester.pumpWidget(const SizedBox.shrink());
      await launch(tester, store: store);
      expect(find.text('@zoe.w'), findsOneWidget);
      expect(find.text('Zoë Wong'), findsNWidgets(3));
    },
  );

  testWidgets('validation and Escape keep edits until a discard is confirmed', (
    tester,
  ) async {
    final store = _Store();
    await launch(tester, store: store);
    await tap(tester, find.text('Edit profile'));
    await tester.enterText(field('first'), ' ');
    await tester.enterText(field('email'), 'invalid');
    await tester.enterText(field('username'), 'x');
    await tap(tester, find.text('Save changes'));
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.textContaining('Enter a first name'), findsOneWidget);
    expect(find.textContaining('Use 3–32'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tap(tester, find.text('Cancel').last);
    expect(find.text('invalid'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    await tap(tester, find.text('Discard'));
    expect(find.text('@alex.morgan'), findsOneWidget);
    expect(store.saved, isNull);
  });

  testWidgets(
    'unavailable storage supports retry and preserves the draft on save failure',
    (tester) async {
      final store = _Store()..unavailable = true;
      await launch(tester, store: store);
      expect(find.text('Profile unavailable'), findsWidgets);
      store.unavailable = false;
      await tap(tester, find.text('Retry'));
      await tap(tester, find.text('Edit profile'));
      await tester.enterText(field('first'), 'Ada');
      store.unavailable = true;
      await tap(tester, find.text('Save changes'));
      expect(find.textContaining('Your edits are still here'), findsOneWidget);
      expect(find.text('Ada'), findsOneWidget);
      expect(store.saved, isNull);
      store.unavailable = false;
      await tap(tester, find.text('Save changes'));
      expect(store.saved!.info.first, 'Ada');
    },
  );

  testWidgets(
    'permissions stay read only and password changes require credentials',
    (tester) async {
      final store = _Store();
      await launch(tester, store: store);
      await tap(tester, find.text('View permissions'));
      expect(find.text('Manage rooms and devices'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tap(tester, find.text('Close'));
      await tap(tester, find.text('Change password'));
      await tester.enterText(
        find.byKey(const ValueKey('current-password')),
        'RoomSense42',
      );
      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'Prototype42',
      );
      await tester.enterText(
        find.byKey(const ValueKey('confirm-password')),
        'Prototype42',
      );
      await tap(tester, find.text('Save password'));
      expect(store.saved!.activity.first.event, ProfileEvent.password);
      await tap(tester, find.text('Two-factor authentication'));
      await tap(tester, find.text('Simulate enabling'));
      expect(find.text('Enabled'), findsOneWidget);
      await tap(tester, find.text('View all'));
      expect(find.text('Account activity'), findsOneWidget);
      expect(find.text('Two-factor authentication enabled'), findsWidgets);
      await tap(tester, find.text('Close'));
      await tap(tester, find.text('Sessions'));
      expect(find.textContaining('This computer'), findsOneWidget);
      await tap(tester, find.text('Close'));
      await tap(tester, find.text('Sign out'));
      await tap(tester, find.text('Sign out').last);
      expect(find.byType(Sidebar), findsNothing);
      expect(store.saved!.activity.first.event, ProfileEvent.logout);
      expect(find.text('Continue as Alex Morgan'), findsNothing);
      expect(find.textContaining('sam.lee@roomsense.example'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'alex.morgan@roomsense.example',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'RoomSense42',
      );
      await tap(tester, find.text('Sign in'));
      expect(find.text('Incorrect email or password.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'Prototype42',
      );
      await tap(tester, find.text('Sign in'));
      expect(find.byType(Sidebar), findsOneWidget);
      await openProfile(tester);
      await tap(tester, find.text('Two-factor authentication'));
      await tap(tester, find.text('Simulate disabling'));
      expect(store.saved!.twoFactor, isFalse);
    },
  );

  testWidgets('preference shortcuts open each shared tab and reflect changes', (
    tester,
  ) async {
    final settings = await launch(tester);
    for (final group in [
      SettingsGroup.appearance,
      SettingsGroup.measurements,
      SettingsGroup.region,
      SettingsGroup.notifications,
    ]) {
      await tap(tester, find.text(group.label));
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byKey(ObjectKey(group)), findsOneWidget);
      if (group == SettingsGroup.measurements) {
        await tap(tester, find.byKey(const ValueKey('temperature')));
        await tap(tester, find.text('Fahrenheit (°F)'));
        expect(settings.value.get(Pref.temperature), '°F');
      }
      await openProfile(tester);
    }
    expect(find.textContaining('°F ·'), findsOneWidget);
  });

  testWidgets(
    'a saved picture can be removed and the responsive profile works in French',
    (tester) async {
      final store = _Store()
        ..saved = ProfileRecord((
          first: 'Alex',
          last: 'Morgan',
          username: 'alex.morgan',
          email: 'a@example.org',
          bio: '',
          photo: File('assets/images/mark.png').readAsBytesSync(),
        ), const []);
      final settings = await launch(tester, store: store);
      await tap(tester, find.text('Edit profile'));
      await tap(tester, find.text('Remove picture'));
      expect(find.text('Add picture'), findsOneWidget);
      await tap(tester, find.text('Save changes'));
      expect(store.saved!.info.photo, isNull);
      tester.view.physicalSize = const Size(680, 630);
      settings
        ..set(Pref.language, 'fr')
        ..set(Pref.size, 130)
        ..set(Pref.theme, 'dark');
      await tester.pumpAndSettle();
      expect(find.text('Informations du compte'), findsOneWidget);
      await tap(tester, find.text('Modifier le profil'));
      expect(find.text('Ajouter une photo'), findsOneWidget);
      await tap(tester, find.text('Annuler'));
      expect(tester.takeException(), isNull);
    },
  );
}
