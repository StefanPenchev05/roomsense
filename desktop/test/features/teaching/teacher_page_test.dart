import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/teaching/infrastructure/teaching_store.dart';
import 'package:roomsense/features/teaching/presentation/profile_editor.dart';
import 'package:roomsense/features/teaching/presentation/teaching_scope.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

class _Store extends MemoryTeachingStore {
  Completer<void>? waiting;
  bool failRead = false, failWrite = false;
  int reads = 0;
  @override
  Future<TeachingBook?> read(String account) async {
    reads++;
    await waiting?.future;
    if (failRead) throw StateError('unavailable');
    return super.read(account);
  }

  @override
  Future<void> write(
    TeachingBook data, {
    required void Function() checkAccess,
  }) async {
    if (failWrite) throw StateError('unavailable');
    await super.write(data, checkAccess: checkAccess);
  }
}

void main() {
  late _Store store;
  late SettingsController settings;
  late SimulatedTelemetryRepository sim;
  late DesktopShellState shell;

  Future<void> start(
    WidgetTester t, {
    bool viewer = true,
    Scenario scenario = Scenario.normal,
    bool french = false,
    bool viaProfile = false,
    bool delayed = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 800);
    addTearDown(t.view.reset);
    settings = SettingsController()..set(Pref.automatic, false);
    addTearDown(settings.dispose);
    if (french) {
      settings
        ..set(Pref.language, 'fr')
        ..set(Pref.temperature, '°F')
        ..set(Pref.theme, 'dark')
        ..set(Pref.reduceMotion, true)
        ..set(Pref.size, 130);
    }
    final auth = SimulatedAuthentication(iterations: 2);
    await auth.signIn(
      viewer ? demoEmails[1] : operatorEmail,
      demoPassword,
      remember: true,
    );
    store = _Store();
    if (delayed) store.waiting = Completer();
    sim = SimulatedTelemetryRepository()..scenario = scenario;
    await t.pumpWidget(
      RoomSenseApp(
        authentication: auth,
        profileStore: auth.profiles,
        teachingStore: store,
        overviewRepository: sim,
        settings: settings,
      ),
    );
    await t.pumpAndSettle();
    shell = t.state(find.byType(DesktopShell));
    if (viaProfile) {
      shell.showProfile();
    } else {
      shell.selectSection(Section.teaching);
    }
    await t.pump();
    if (!delayed) await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  Future<void> field(WidgetTester t, String k, String value) async {
    await t.ensureVisible(key(k));
    await t.enterText(key(k), value);
    await t.pumpAndSettle();
  }

  TeachingBook book(WidgetTester t) =>
      TeachingScope.of(t.element(find.byWidget(Section.teaching.page)))
          .current!;
  testWidgets(
    'viewer opens from Profile, validates targets and saves a classroom without changing room rules',
    (t) async {
      await start(t, viaProfile: true);
      final directory = sim.management.directory;
      await tap(t, find.text('Teaching profiles'));
      expect(find.text('No saved profiles yet'), findsOneWidget);
      await tap(t, find.text('New profile'));
      await tap(t, key('save-teaching'));
      expect(
        find.text('Enter a profile name of up to 60 characters.'),
        findsOneWidget,
      );
      await field(t, 'teaching-name', 'Examination');
      await field(t, 'target-cool', '32');
      expect(find.text('Choose a higher maximum.'), findsOneWidget);
      await field(t, 'target-cool', '18.5');
      await tap(t, find.text('Classroom'));
      await field(t, 'target-students', '32');
      expect(find.text('Allow at least one seat per student.'), findsOneWidget);
      await field(t, 'target-capacity', '40');
      await tap(t, key('confirmed-availability'));
      await tap(t, key('required-projector'));
      await tap(t, key('preferred-projector'));
      await tap(t, key('required-board'));
      await tap(t, find.text('Step-free access'));
      await field(t, 'teaching-locations', 'North, Annex');
      await tap(t, key('save-teaching'));
      final saved = book(t).active!;
      expect(saved.name, 'Examination');
      expect(saved.targets[Target.cool], 18.5);
      expect(saved.targets[Target.capacity], 40);
      expect(saved.requiredFacilities, {Facility.board});
      expect(saved.preferredFacilities, {Facility.projector});
      expect(saved.accessibility, {Accessibility.stepFree});
      expect(saved.locations, 'North, Annex');
      expect(saved.requireAvailability, isFalse);
      expect(sim.management.directory, same(directory));
      expect(sim.management.log.changes, isEmpty);
      shell.selectSection(Section.rooms);
      await t.pumpAndSettle();
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add room'))
            .onPressed,
        isNull,
      );
      shell.selectSection(Section.teaching);
      await t.pumpAndSettle();
      expect(find.text('Examination'), findsOneWidget);
      expect(store.reads, 1);
    },
  );

  testWidgets(
    'operator duplicates a profile, changes defaults, switches and removes profiles',
    (t) async {
      await start(t, viewer: false);
      await tap(t, find.text('Customise template'));
      await tap(t, key('save-teaching'));
      await tap(t, find.text('Duplicate'));
      await field(t, 'teaching-name', 'Workshop');
      await tap(t, key('save-teaching'));
      expect(book(t).active!.name, 'Workshop');
      expect(book(t).preferred!.name, 'Standard lecture');
      await tap(t, find.text('Set as default'));
      await tap(t, key('active-teaching-profile'));
      await tap(t, find.widgetWithText(MenuItemButton, 'Standard lecture'));
      expect(book(t).active!.name, 'Standard lecture');
      expect(book(t).preferred!.name, 'Workshop');
      await tap(t, find.byTooltip('Remove profile'));
      await tap(t, find.widgetWithText(FilledButton, 'Remove'));
      expect(book(t).active!.name, 'Workshop');
      await tap(t, find.byTooltip('Remove profile'));
      await tap(t, find.widgetWithText(FilledButton, 'Remove'));
      expect(find.text('No saved profiles yet'), findsOneWidget);
    },
  );

  testWidgets(
    'live comparison feedback highlights conflicts, saves and resets choices',
    (t) async {
      await start(t);
      await tap(t, find.text('Compare criteria'));
      await tap(t, key('compare-climate'));
      await tap(t, find.widgetWithText(MenuItemButton, 'Temperature · Strong'));
      expect(find.text('Conflicting comparisons'), findsOneWidget);
      await tap(t, key('save-teaching'));
      expect(find.text('Conflicting comparisons'), findsOneWidget);
      await tap(t, find.text('Compare criteria'));
      await tap(t, find.text('Reset to equal importance'));
      await tap(t, key('save-teaching'));
      expect(book(t).active!.priorities.choices.values, everyElement(0));
      expect(find.text('Consistent comparisons'), findsOneWidget);
    },
  );

  testWidgets(
    'failed reads retry and failed saves preserve the draft while the backend is offline',
    (t) async {
      await start(t, delayed: true, scenario: Scenario.backend);
      expect(find.byType(Skeleton), findsOneWidget);
      store.failRead = true;
      store.waiting!.complete();
      await t.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      expect(find.text('Couldn’t load teaching profiles.'), findsOneWidget);
      store.failRead = false;
      await tap(t, find.text('Retry'));
      expect(find.textContaining('still save profiles'), findsOneWidget);
      await tap(t, find.text('New profile'));
      await field(t, 'teaching-name', 'Seminar');
      store.failWrite = true;
      await tap(t, key('save-teaching'));
      expect(
        find.text('Couldn’t save preferences. Try again.'),
        findsOneWidget,
      );
      expect(book(t).profiles, isEmpty);
      expect(find.text('Seminar'), findsOneWidget);
      store.failWrite = false;
      await tap(t, key('save-teaching'));
      expect(book(t).active!.name, 'Seminar');
    },
  );

  testWidgets(
    'calendar and clock record a UTC interval and configurable preparation time',
    (t) async {
      await start(t);
      await tap(t, find.text('Customise template'));
      await tap(t, find.text('Classroom'));
      await tap(t, key('schedule'));
      await tap(t, find.text('OK'));
      await tap(t, find.text('OK'));
      await tap(t, find.text('0 min'));
      await tap(t, find.widgetWithText(MenuItemButton, '15 min'));
      expect(find.textContaining('Room needed from'), findsOneWidget);
      await tap(t, key('save-teaching'));
      final saved = book(t).active!;
      expect(saved.startsAt!.isUtc, isTrue);
      expect(
        saved.endsAt!.difference(saved.availableFrom!),
        const Duration(minutes: 75),
      );
    },
  );

  testWidgets(
    'Settings uses the same profile and suggests locations from the shared directory',
    (t) async {
      await start(t, viewer: false);
      await sim.management.save(
        info: const RoomInfo(
          'Workshop Hall',
          RoomKind.classroom,
          location: 'South campus',
        ),
        devices: {},
        observed: DateTime.now(),
      );
      shell.selectSection(Section.settings);
      await t.pumpAndSettle();
      await tap(t, find.byKey(const ValueKey(SettingsGroup.account)));
      await tap(t, find.text('Teaching profiles'));
      await tap(t, find.text('Customise template'));
      await tap(t, find.text('Classroom'));
      await tap(t, find.text('South campus'));
      await tap(t, key('save-teaching'));
      expect(book(t).active!.locations, 'South campus');
      await tap(t, find.text('Edit profile'));
      await field(t, 'target-cool', '16');
      await tap(t, find.text('Reset comfort'));
      await tap(t, key('save-teaching'));
      expect(book(t).active!.targets[Target.cool], 20);
      expect(book(t).active!.locations, 'South campus');
      await tap(t, find.text('Edit profile'));
      await tap(t, find.text('Restore defaults'));
      await tap(t, find.widgetWithText(FilledButton, 'Restore defaults'));
      expect(book(t).active!.locations, 'South campus');
      await tap(t, key('save-teaching'));
      expect(book(t).active!.locations, isEmpty);
      expect(book(t).active!.name, 'Standard lecture');
    },
  );

  testWidgets(
    'a timed-out initial read can retry without a late result replacing the book',
    (t) async {
      await start(t, delayed: true);
      final old = store.waiting!;
      await t.pump(const Duration(seconds: 16));
      await t.pumpAndSettle();
      expect(find.text('Couldn’t load teaching profiles.'), findsOneWidget);
      store.waiting = null;
      await tap(t, find.text('Retry'));
      await tap(t, find.text('Customise template'));
      await tap(t, key('save-teaching'));
      old.complete();
      await t.pumpAndSettle();
      expect(book(t).active!.name, 'Standard lecture');
    },
  );

  testWidgets(
    'compact French, Fahrenheit and Escape protect unsaved changes at large text sizes',
    (t) async {
      await start(t, french: true);
      t.view.physicalSize = const Size(650, 800);
      await t.pumpAndSettle();
      expect(find.textContaining('68,0°F'), findsOneWidget);
      await tap(t, find.text('Personnaliser le modèle'));
      await field(t, 'target-cool', '69,8');
      await tap(t, find.text('Salle de classe'));
      await tap(t, find.text('Importance'));
      expect(find.textContaining('Simulation AHP'), findsWidgets);
      t.view.physicalSize = const Size(480, 520);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tap(t, find.widgetWithText(FilledButton, 'Ignorer'));
      expect(find.byType(ProfileEditor), findsNothing);
      expect(book(t).profiles, isEmpty);
    },
  );
}
