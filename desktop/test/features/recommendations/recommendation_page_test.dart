import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/features/recommendations/domain/recommendation.dart';
import 'package:roomsense/features/recommendations/infrastructure/recommendation_store.dart';
import 'package:roomsense/features/recommendations/presentation/recommendation_scope.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/teaching/domain/priorities.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/teaching/infrastructure/teaching_store.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

class _Store extends MemoryRecommendationStore {
  Completer<void>? barrier;
  bool fail = false;
  @override
  Future<List<Recommendation>> read(String owner) async {
    await barrier?.future;
    return super.read(owner);
  }

  @override
  Future<void> write(
    String owner,
    List<Recommendation> rows, {
    required void Function() checkAccess,
  }) async {
    if (fail) throw StateError('unavailable');
    await super.write(owner, rows, checkAccess: checkAccess);
  }
}

void main() {
  late _Store store;
  late SettingsController settings;
  late SimulatedTelemetryRepository sim;
  late MemoryTeachingStore profiles;
  late String owner;
  late DesktopShellState shell;
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  BuildContext page(WidgetTester t) =>
      t.element(find.byWidget(Section.recommendations.page));
  Future<void> start(
    WidgetTester t, {
    bool viewer = true,
    bool delayed = false,
    bool conflict = false,
    bool french = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 800);
    addTearDown(t.view.reset);
    settings = SettingsController()..set(Pref.automatic, false);
    addTearDown(settings.dispose);
    if (french) {
      settings
        ..set(Pref.language, 'fr')
        ..set(Pref.size, 130)
        ..set(Pref.theme, 'dark')
        ..set(Pref.reduceMotion, true)
        ..set(Pref.temperature, '°F');
    }
    final auth = SimulatedAuthentication(iterations: 2);
    final grant = await auth.signIn(
      viewer ? demoEmails[1] : operatorEmail,
      demoPassword,
      remember: true,
    );
    owner = grant.account.id;
    store = _Store();
    if (delayed) store.barrier = Completer();
    profiles = MemoryTeachingStore();
    final teaching = TeachingBook(owner)
        .put(
          TeachingProfile(
            id: 1,
            name: 'Seminar',
            requiredFacilities: {Facility.computers},
          ),
        )
        .put(
          TeachingProfile(
            id: 2,
            name: 'Workshop',
            locations: 'B-204',
            preferredFacilities: {Facility.tables},
            priorities: conflict
                ? Priorities({
                    Comparison.climate: 4,
                    Comparison.moistureAir: 4,
                    Comparison.air: -4,
                  })
                : null,
          ),
        );
    await profiles.write(teaching, checkAccess: () {});
    sim = SimulatedTelemetryRepository()..scenario = Scenario.normal;
    await t.pumpWidget(
      RoomSenseApp(
        authentication: auth,
        profileStore: auth.profiles,
        teachingStore: profiles,
        recommendationStore: store,
        overviewRepository: sim,
        settings: settings,
      ),
    );
    await t.pumpAndSettle();
    shell = t.state(find.byType(DesktopShell));
    shell.selectSection(Section.recommendations);
    await t.pump();
    if (!delayed) await t.pumpAndSettle();
  }

  testWidgets(
    'viewer loads an active profile, makes a temporary adjustment and evaluates a decision path',
    (t) async {
      await start(t, delayed: true);
      expect(find.byType(Skeleton), findsWidgets);
      store.barrier!.complete();
      await t.pumpAndSettle();
      expect(find.text('Workshop'), findsOneWidget);
      await tap(t, key('adjust-request'));
      await t.enterText(key('target-students'), '17');
      await tap(t, key('save-teaching'));
      await tap(t, key('run-request'));
      final result = RecommendationScope.of(page(t)).history.single;
      expect(result.request.profile.targets[Target.students], 17);
      expect(
        (await profiles.read(owner))!.active!.targets[Target.students],
        20,
      );
      expect(result.ranked.length, greaterThanOrEqualTo(2));
      expect(find.text('Open Office'), findsNothing);
      await tap(t, key('tab-tree'));
      expect(find.text('Mandatory safety check'), findsOneWidget);
      await tap(t, find.textContaining('Open Office · Schedule unavailable'));
      expect(find.text('Decision path'), findsOneWidget);
      expect(find.text('Excluded here'), findsOneWidget);
      await tap(t, find.text('Back to results'));
      await tap(t, key('tab-excluded'));
      expect(find.text('Open Office'), findsOneWidget);
      expect(find.text('Explain score'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'operator compares eligible rooms and repeats a snapshot without replacing its input',
    (t) async {
      await start(t, viewer: false);
      await tap(t, key('run-request'));
      final session = RecommendationScope.of(page(t));
      final result = session.history.single;
      for (final r in result.ranked.take(2)) {
        await tap(t, key('compare-${r.id}'));
      }
      await tap(t, key('show-comparison'));
      expect(find.text('Compare classrooms'), findsOneWidget);
      expect(find.textContaining('fit ·'), findsWidgets);
      await tap(t, find.text('Back to results'));
      await tap(t, key('explain-room-3'));
      expect(find.textContaining('weight ='), findsNWidgets(4));
      expect(find.textContaining(' / 100'), findsOneWidget);
      await tap(t, key('recommendation-history'));
      await tap(t, key('history-0'));
      expect(find.textContaining('Historical snapshot'), findsOneWidget);
      await tap(t, find.text('Repeat request'));
      expect(session.history, hasLength(2));
      expect(session.history.last, same(result));
      expect(find.textContaining('Historical snapshot'), findsNothing);
      await tap(t, key('explain-room-3'));
      await tap(t, find.widgetWithText(TextButton, 'Live monitoring'));
      expect(find.byWidget(Section.monitoring.page), findsOneWidget);
    },
  );
  testWidgets(
    'conflicts prevent scoring, switching profiles does not change the active profile',
    (t) async {
      await start(t, conflict: true);
      expect(t.widget<FilledButton>(key('run-request')).onPressed, isNull);
      expect(find.textContaining('Conflicting comparisons.'), findsOneWidget);
      await tap(t, key('request-profile'));
      await tap(t, find.widgetWithText(MenuItemButton, 'Seminar').first);
      await tap(t, key('run-request'));
      expect(
        RecommendationScope.of(page(t)).history.single.ranked.single.name,
        'Lab 204',
      );
      expect((await profiles.read(owner))!.activeId, 2);
      await tap(t, find.text('Open Teacher preferences'));
      expect(find.byWidget(Section.teaching.page), findsOneWidget);
    },
  );
  testWidgets(
    'failed request, offline, empty directory, retry and stale readings keep old scores separate',
    (t) async {
      await start(t);
      store.fail = true;
      await tap(t, key('run-request'));
      expect(find.textContaining('Couldn’t complete'), findsOneWidget);
      store.fail = false;
      sim.scenario = Scenario.empty;
      await tap(t, find.text('Retry'));
      expect(find.text('No registered classrooms.'), findsOneWidget);
      sim.scenario = Scenario.normal;
      await tap(t, find.text('Retry'));
      final session = RecommendationScope.of(page(t));
      expect(session.history, hasLength(1));
      await OverviewScope.of(page(t)).controller.refresh();
      await t.pumpAndSettle();
      expect(find.textContaining('Outdated results'), findsOneWidget);
      sim.scenario = Scenario.offline;
      await tap(t, key('run-request'));
      expect(find.textContaining('Room service unavailable.'), findsOneWidget);
      expect(find.text('Explain score'), findsWidgets);
      expect(session.history, hasLength(1));
      sim.scenario = Scenario.normal;
      await tap(t, find.text('Retry'));
      expect(find.textContaining('Outdated results'), findsNothing);
      expect(session.history, hasLength(2));
    },
  );
  testWidgets(
    'enlarged French dark mode, regional units, resizing and reduced motion',
    (t) async {
      await start(t, french: true);
      expect(find.text('Trouver une salle'), findsOneWidget);
      expect(find.textContaining('°F'), findsWidgets);
      await tap(t, key('run-request'));
      for (final size in const [
        Size(640, 480),
        Size(420, 720),
        Size(1920, 1080),
        Size(2560, 1440),
        Size(3440, 1440),
        Size(650, 800),
      ]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      await tap(t, key('tab-tree'));
      expect(find.text('Contrôle de sécurité obligatoire'), findsOneWidget);
      await tap(t, key('tab-ranked'));
      await tap(t, key('explain-room-5'));
      expect(find.text('Parcours de décision'), findsOneWidget);
      expect(find.textContaining('Conformité de'), findsNWidgets(4));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'a required location narrows the ranking, and a room visit preserves the last request',
    (t) async {
      await start(t);
      await tap(t, find.textContaining('Require location ·'));
      await tap(t, key('run-request'));
      final session = RecommendationScope.of(page(t));
      expect(session.history.single.ranked.single.name, 'Lab 204');
      await tap(t, key('explain-room-3'));
      await tap(t, find.widgetWithText(TextButton, 'Room details'));
      expect(find.byWidget(Section.rooms.page), findsOneWidget);
      expect(find.textContaining('Simulated classroom'), findsOneWidget);
      shell.selectSection(Section.recommendations);
      await t.pumpAndSettle();
      expect(key('explain-room-3'), findsOneWidget);
      expect(find.text('Ranked · 1'), findsOneWidget);
      await tap(t, key('explain-room-3'));
      await tap(t, find.widgetWithText(TextButton, 'Analytics'));
      expect(find.byWidget(Section.analytics.page), findsOneWidget);
    },
  );

  testWidgets(
    'no match offers exclusions without inventing scores and adjustment restores alternatives',
    (t) async {
      await start(t);
      await tap(t, key('adjust-request'));
      await t.enterText(key('target-capacity'), '99');
      await tap(t, key('save-teaching'));
      await tap(t, key('run-request'));
      expect(find.textContaining('No eligible classrooms.'), findsOneWidget);
      expect(find.text('Explain score'), findsNothing);
      await tap(t, find.text('Review exclusions'));
      expect(find.textContaining('99 required'), findsNWidgets(6));
      expect(find.text('See checks'), findsNWidgets(6));
      await tap(t, key('adjust-request'));
      await t.enterText(key('target-capacity'), '20');
      await tap(t, key('save-teaching'));
      expect(find.text('See checks'), findsNothing);
      await tap(t, key('run-request'));
      expect(find.text('Explain score'), findsWidgets);
    },
  );
}
