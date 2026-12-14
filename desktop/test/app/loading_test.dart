import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/monitoring/presentation/widgets/comparison_card.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/overview/presentation/widgets/metric_tiles.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_skeletons.dart';
import 'package:roomsense/features/users/domain/account.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/local_profile_store.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';
import 'package:roomsense/features/users/presentation/auth/access_page.dart';
import 'package:roomsense/features/users/presentation/profile_page.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

import '../signed_in_app.dart';

class _Preferences implements PreferencesStore {
  final readResult = Completer<Map<String, dynamic>?>();
  @override
  Future<Map<String, dynamic>?> read() => readResult.future;
  @override
  Future<void> write(Map<String, Object> values) async {}
}

class _Profiles extends MemoryProfileStore {
  var readResult = Completer<ProfileRecord?>();
  @override
  Future<ProfileRecord?> read(String accountId) => readResult.future;
}

class _Telemetry extends SimulatedTelemetryRepository {
  final requests = <Completer<Snapshot>>[];
  @override
  Future<Snapshot> fetch() {
    final request = Completer<Snapshot>();
    requests.add(request);
    return request.future;
  }

  Future<void> resolve([Scenario mode = Scenario.live]) async {
    scenario = mode;
    requests.last.complete(await super.fetch());
  }
}

void window(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 900);
  addTearDown(tester.view.reset);
}

Future<void> frame(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump();
}

Future<_Telemetry> _launch(
  WidgetTester tester, {
  SettingsController? settings,
}) async {
  window(tester);
  final repository = _Telemetry();
  final app = await signedInApp();
  await tester.pumpWidget(
    RoomSenseApp(
      authentication: app.authentication,
      profileStore: app.profileStore,
      overviewRepository: repository,
      settings: settings,
    ),
  );
  await frame(tester);
  return repository;
}

Future<void> open(WidgetTester tester, Section section) async {
  await tester.tap(
    find.descendant(
      of: find.byType(Sidebar),
      matching: find.text(section.label),
    ),
  );
  await frame(tester);
}

Future<void> category(WidgetTester tester, SettingsGroup group) async {
  final tab = find.byKey(ValueKey(group));
  await tester.ensureVisible(tab);
  await frame(tester);
  await tester.tap(tab);
  await frame(tester);
}

void main() {
  testWidgets(
    'preferences and remembered sessions gate the workspace in order',
    (tester) async {
      window(tester);
      final store = _Preferences();
      final settings = SettingsController.restoring(store);
      addTearDown(settings.dispose);
      final app = RoomSenseApp.simulated(settings: settings, slowStart: true);
      await app.authentication.signIn(
        demoEmails.first,
        demoPassword,
        remember: true,
      );
      await tester.pumpWidget(app);
      expect(find.text('Loading preferences…'), findsOneWidget);
      expect(find.byType(DesktopShell), findsNothing);
      expect(find.byType(TextField), findsNothing);
      store.readResult.complete({
        'version': 1,
        'theme': 'dark',
        'reduceMotion': true,
      });
      await frame(tester);
      expect(find.text('Restoring session…'), findsOneWidget);
      final context = tester.element(find.byType(Skeleton));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(MediaQuery.disableAnimationsOf(context), isTrue);
      expect(find.byType(DesktopShell), findsNothing);
      expect(find.byType(AccessPage), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await frame(tester);
      expect(find.byType(MetricSkeleton), findsOneWidget);
      expect(find.bySemanticsLabel('Loading profile…'), findsOneWidget);
      expect(find.byType(AccessPage), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      expect(find.text('Alex Morgan'), findsOneWidget);
      expect(find.byType(MetricTiles), findsOneWidget);
    },
  );

  testWidgets('failed preference and session reads resolve safely to sign in', (
    tester,
  ) async {
    window(tester);
    final store = _Preferences();
    final settings = SettingsController.restoring(store);
    addTearDown(settings.dispose);
    final app = RoomSenseApp.simulated(settings: settings);
    (app.authentication as SimulatedAuthentication).available = false;
    await tester.pumpWidget(app);
    store.readResult.completeError(StateError('unreadable'));
    await tester.pumpAndSettle();
    expect(settings.state, SaveState.unavailable);
    expect(find.byType(Skeleton), findsNothing);
    expect(find.byType(DesktopShell), findsNothing);
    expect(find.byType(AccessPage), findsOneWidget);
    expect(find.text(AuthFailure.unavailable.message), findsOneWidget);
  });

  testWidgets(
    'one pending snapshot follows navigation and resolves in analytics',
    (tester) async {
      final repo = await _launch(tester);
      expect(find.byType(MetricSkeleton), findsOneWidget);
      expect(find.byType(ChartSkeleton), findsOneWidget);
      expect(find.bySemanticsLabel('Syncing measurements…'), findsOneWidget);
      expect(find.text('No rooms registered'), findsNothing);
      await open(tester, Section.monitoring);
      expect(find.byType(ChartSkeleton), findsNWidgets(Metric.values.length));
      expect(find.byType(ComparisonCard), findsNothing);
      await open(tester, Section.rooms);
      expect(find.bySemanticsLabel('Loading rooms…'), findsOneWidget);
      expect(find.text('Add room'), findsNothing);
      await open(tester, Section.devices);
      expect(find.bySemanticsLabel('Loading devices…'), findsOneWidget);
      await open(tester, Section.settings);
      await category(tester, SettingsGroup.monitoring);
      expect(find.bySemanticsLabel('Loading rooms…'), findsOneWidget);
      expect(find.text('Automatic refresh'), findsOneWidget);
      await category(tester, SettingsGroup.connection);
      expect(find.text('Connecting…'), findsOneWidget);
      expect(find.text('Unknown'), findsNothing);
      await open(tester, Section.analytics);
      expect(find.byType(TableSkeleton), findsOneWidget);
      expect(find.byType(ChartSkeleton), findsOneWidget);
      expect(repo.requests, hasLength(1));
      await repo.resolve();
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      expect(find.text('Room comparison'), findsOneWidget);
      await open(tester, Section.rooms);
      expect(find.text('Add room'), findsOneWidget);
      expect(repo.requests, hasLength(1));
    },
  );

  testWidgets(
    'a timed-out read can retry to empty and ignores a late response',
    (tester) async {
      final settings = SettingsController()..set(Pref.timeout, 1);
      addTearDown(settings.dispose);
      final repo = await _launch(tester, settings: settings);
      await open(tester, Section.analytics);
      await tester.pump(const Duration(seconds: 1));
      await frame(tester);
      expect(find.text('Couldn’t load history'), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
      await tester.tap(find.text('Retry'));
      await frame(tester);
      expect(find.byType(ChartSkeleton), findsOneWidget);
      await repo.resolve(Scenario.empty);
      repo.requests.first.complete(
        await SimulatedTelemetryRepository().fetch(),
      );
      await tester.pumpAndSettle();
      expect(find.text('No rooms registered'), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
      await open(tester, Section.devices);
      expect(find.text('No registered devices'), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
    },
  );

  testWidgets(
    'live polls and failed refreshes keep the displayed chart mounted',
    (tester) async {
      final repo = await _launch(tester);
      await open(tester, Section.monitoring);
      final reserved = tester.getSize(find.byType(ChartSkeleton).first);
      await repo.resolve();
      await tester.pumpAndSettle();
      final chart = find.byType(ComparisonCard).first;
      final populated = tester.getSize(chart);
      expect(reserved.width, populated.width);
      // The default six-room comparison should fit within one row of the placeholder.
      expect(reserved.height, closeTo(populated.height, 32));
      final original = tester.state(chart);
      final feed = OverviewScope.of(tester.element(chart)).controller.feed;
      for (final fail in [false, true]) {
        await tester.pump(feed.interval);
        await frame(tester);
        expect(feed.loading, isTrue);
        expect(find.byType(Skeleton), findsNothing);
        expect(tester.state(chart), same(original));
        if (fail) {
          repo.requests.last.completeError(StateError('offline'));
        } else {
          await repo.resolve();
        }
        await frame(tester);
        expect(feed.failed, fail);
        expect(find.byType(Skeleton), findsNothing);
        expect(find.text('Recent readings'), findsOneWidget);
      }
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      await open(tester, Section.overview);
      expect(find.byType(MetricTiles), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
    },
  );

  testWidgets('profile, sidebar and account settings share a retryable read', (
    tester,
  ) async {
    window(tester);
    final profiles = _Profiles();
    await tester.pumpWidget(await signedInApp(profileStore: profiles));
    await frame(tester);
    expect(find.text('Profile unavailable'), findsNothing);
    await open(tester, Section.settings);
    await category(tester, SettingsGroup.account);
    expect(find.byType(Skeleton), findsWidgets);
    expect(find.text('Profile unavailable'), findsNothing);
    await tester.tap(find.text('My profile'));
    await frame(tester);
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byType(LoadingRegion), findsOneWidget);
    expect(find.text('Edit profile'), findsNothing);
    profiles.readResult.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Profile unavailable'), findsWidgets);
    expect(find.byType(Skeleton), findsNothing);
    profiles.readResult = Completer<ProfileRecord?>();
    await tester.tap(find.text('Retry'));
    await frame(tester);
    expect(find.byType(Skeleton), findsWidgets);
    profiles.readResult.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.byType(Skeleton), findsNothing);
  });

  testWidgets(
    'pulse follows system appearance, high contrast and reduced motion',
    (tester) async {
      final platform = tester.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
      platform.platformBrightnessTestValue = Brightness.dark;
      final settings = SettingsController();
      addTearDown(settings.dispose);
      final repo = await _launch(tester, settings: settings);
      final shape = find.byType(SkeletonBar).first;
      Brightness appearance() => Theme.of(tester.element(shape)).brightness;
      final fade = find.descendant(
        of: shape,
        matching: find.byType(FadeTransition),
      );
      double opacity() => tester.widget<FadeTransition>(fade).opacity.value;
      expect(appearance(), Brightness.dark);
      final initial = opacity();
      await tester.pump(const Duration(milliseconds: 320));
      expect(opacity(), isNot(initial));
      settings
        ..set(Pref.theme, 'light')
        ..set(Pref.reduceMotion, true);
      await frame(tester);
      expect(appearance(), Brightness.light);
      expect(opacity(), 1);
      await tester.pump(const Duration(milliseconds: 440));
      expect(opacity(), 1);
      settings.set(Pref.reduceMotion, false);
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      await frame(tester);
      expect(opacity(), 1);
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        highContrast: true,
      );
      await frame(tester);
      expect(fade, findsNothing);
      final container = tester.widget<Container>(
        find.descendant(of: shape, matching: find.byType(Container)),
      );
      expect((container.decoration! as BoxDecoration).border, isNotNull);
      settings.set(Pref.language, 'fr');
      await frame(tester);
      expect(
        find.bySemanticsLabel('Synchronisation des mesures…'),
        findsOneWidget,
      );
      await repo.resolve();
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonBar), findsNothing);
    },
  );

  testWidgets(
    'pending sections reflow from compact to fullscreen and ultrawide',
    (tester) async {
      final settings = SettingsController()
        ..set(Pref.timeout, 60)
        ..set(Pref.size, 130);
      addTearDown(settings.dispose);
      final repo = await _launch(tester, settings: settings);
      final shell = tester.state<DesktopShellState>(find.byType(DesktopShell));
      for (final section in [
        Section.overview,
        Section.monitoring,
        Section.analytics,
        Section.rooms,
        Section.devices,
      ]) {
        shell.selectSection(section);
        await frame(tester);
        for (final size in const [
          Size(320, 640),
          Size(680, 720),
          Size(1920, 1080),
          Size(3440, 1440),
        ]) {
          tester.view.physicalSize = size;
          await frame(tester);
          final shapes = find.descendant(
            of: find.byWidget(section.page),
            matching: find.byType(SkeletonBar),
          );
          expect(shapes, findsWidgets);
          final page = tester.getRect(find.byWidget(section.page));
          for (final shape in shapes.evaluate()) {
            final box = shape.renderObject! as RenderBox;
            final left = box.localToGlobal(Offset.zero).dx;
            expect(left, greaterThanOrEqualTo(page.left - .1));
            expect(left + box.size.width, lessThanOrEqualTo(page.right + .1));
          }
          expect(tester.takeException(), isNull);
        }
      }
      await repo.resolve();
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
    },
  );

  testWidgets('failed device request retries to a completed inventory', (
    tester,
  ) async {
    final repo = await _launch(tester);
    await open(tester, Section.devices);
    repo.requests.single.completeError(StateError('offline'));
    await frame(tester);
    expect(find.byType(Skeleton), findsNothing);
    expect(find.text('Couldn’t load devices.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await frame(tester);
    expect(find.bySemanticsLabel('Loading devices…'), findsOneWidget);
    await repo.resolve();
    await tester.pumpAndSettle();
    expect(find.byType(Skeleton), findsNothing);
    expect(find.text('Search devices'), findsOneWidget);
    expect(find.text('No registered devices'), findsNothing);
  });

  testWidgets(
    'a registered device with no samples is neither loading nor disconnected',
    (tester) async {
      final settings = SettingsController()..set(Pref.automatic, false);
      addTearDown(settings.dispose);
      final repo = await _launch(tester, settings: settings);
      final device = Device('empty', connected: true, lastSeen: DateTime.now());
      repo.requests.single.complete(
        Snapshot(
          rooms: [
            Room(
              id: 'empty',
              name: 'New room',
              devices: [device],
              sensors: const {},
            ),
          ],
          timestamps: const [],
          piOnline: true,
          backendOnline: true,
        ),
      );
      await tester.pumpAndSettle();
      for (final section in [
        Section.overview,
        Section.monitoring,
        Section.analytics,
      ]) {
        if (section != Section.overview) await open(tester, section);
        expect(find.text('No recorded measurements'), findsOneWidget);
        expect(find.byType(Skeleton), findsNothing);
        expect(find.text('Retry'), findsNothing);
      }
      await open(tester, Section.rooms);
      expect(find.text('New room'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
