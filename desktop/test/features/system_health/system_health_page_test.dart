import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/desktop_shell.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/system_health/presentation/system_health_page.dart';
import 'package:roomsense/features/system_health/presentation/health_controller.dart';
import 'package:roomsense/features/system_health/presentation/performance.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

import '../../signed_in_app.dart';

DesktopShellState shell(WidgetTester t) =>
    t.state<DesktopShellState>(find.byType(DesktopShell));
BuildContext page(WidgetTester t) => t.element(find.byType(SystemHealthPage));
HealthController health(WidgetTester t) => HealthScope.of(page(t));
Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> open(WidgetTester t, Section s) async {
  shell(t).selectSection(s);
  await t.pumpAndSettle();
}

Future<void> tab(WidgetTester t, HealthTab tab) =>
    tap(t, find.byKey(ValueKey(tab)));
Future<SimulatedTelemetryRepository> launch(
  WidgetTester t, {
  SettingsController? settings,
  Scenario mode = Scenario.normal,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1360, 940);
  addTearDown(t.view.reset);
  final app = await signedInApp(settings: settings);
  final source = app.overviewRepository as SimulatedTelemetryRepository;
  source.scenario = mode;
  await t.pumpWidget(app);
  if (mode == Scenario.slow) {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    shell(t).selectSection(Section.health);
    await t.pump();
  } else {
    await t.pumpAndSettle();
    await open(t, Section.health);
  }
  return source;
}

void main() {
  testWidgets(
    'service failure is shared by the toolbar, all data sections, health and alerts',
    (t) async {
      await launch(t);
      final model = health(t);
      final alerts = AlertScope.of(page(t)).model;
      expect(find.text('All systems operational'), findsOneWidget);
      await tap(t, find.byTooltip('Simulation scenarios'));
      await tap(t, find.text('PostgreSQL unavailable').last);
      expect(model.feed.snapshot!.online, isFalse);
      expect(
        model.log.report!.point.state(Component.database),
        ServiceState.unavailable,
      );
      expect(alerts.book.active.single.origin.title, 'PostgreSQL unavailable');
      await tap(t, find.text('PostgreSQL').first);
      expect(find.text('Database version'), findsOneWidget);
      expect(find.text('Telemetry pipeline'), findsOneWidget);
      expect(find.text('0 /min'), findsOneWidget);
      for (final s in [
        Section.overview,
        Section.monitoring,
        Section.analytics,
      ]) {
        await open(t, s);
        expect(
          find.descendant(
            of: find.byWidget(s.page),
            matching: find.textContaining('PostgreSQL unavailable'),
          ),
          findsWidgets,
        );
      }
      await open(t, Section.alerts);
      await tap(
        t,
        find
            .descendant(
              of: find.byWidget(Section.alerts.page),
              matching: find.text('PostgreSQL unavailable'),
            )
            .last,
      );
      await tap(
        t,
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('System health'),
        ),
      );
      expect(find.byType(SystemHealthPage), findsOneWidget);
      await tap(t, find.text('Retry'));
      expect(model.feed.snapshot!.online, isTrue);
      expect(
        alerts.book.active.any(
          (r) => r.origin.title == 'PostgreSQL unavailable',
        ),
        isFalse,
      );
    },
  );

  testWidgets(
    'performance drill-down supports historical periods, semantics and keyboard selection',
    (t) async {
      await launch(t);
      await tap(t, find.text('CPU usage'));
      expect(find.byType(Performance), findsOneWidget);
      await tap(t, find.text('7d'));
      expect(health(t).period, Period.week);
      expect(find.text('Service availability'), findsOneWidget);
      final chart = find.byType(Trace);
      await tap(t, chart);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await tap(t, find.byTooltip('Performance metric'));
      await tap(t, find.text('Network latency').last);
      expect(health(t).indicator, Indicator.latency);
      expect(find.textContaining(' ms'), findsWidgets);
    },
  );

  testWidgets(
    'read-only diagnostics retain their original result when telemetry recovers',
    (t) async {
      final source = await launch(t, mode: Scenario.broker);
      final model = health(t);
      final stamp = model.feed.observedAt;
      await tap(t, find.text('Run diagnostics'));
      expect(model.feed.observedAt, stamp);
      expect(model.run!.passed, isFalse);
      expect(
        find.text('Check broker connectivity and publication failures.'),
        findsOneWidget,
      );
      source.scenario = Scenario.recovery;
      await tap(t, find.byTooltip('Refresh health'));
      await tap(t, find.text('Run diagnostics'));
      expect(model.log.diagnostics, hasLength(2));
      expect(model.run!.passed, isTrue);
      expect(model.log.diagnostics.last.passed, isFalse);
      await tab(t, HealthTab.events);
      await t.enterText(find.byType(TextField), 'nonsense');
      await t.pumpAndSettle();
      expect(find.text('No matching events'), findsOneWidget);
      await tap(t, find.text('Clear filters'));
      await tap(t, find.text('Newest first'));
      expect(find.text('Oldest first'), findsOneWidget);
      expect(find.text('Service restored'), findsWidgets);
    },
  );

  testWidgets(
    'device overview opens the shared device dialog and lists failed sensors',
    (t) async {
      await launch(t, mode: Scenario.sensors);
      await open(t, Section.devices);
      await tap(t, find.text('Device health'));
      expect(health(t).component, Component.fleet);
      expect(find.text('Failed sensors'), findsOneWidget);
      await tap(t, find.textContaining('RS-01 ·').first);
      expect(find.text('Device details'), findsOneWidget);
      await tap(t, find.text('Device alerts'));
      expect(find.byWidget(Section.alerts.page), findsOneWidget);
    },
  );

  testWidgets(
    'first load shows one skeleton, a background refresh preserves the page and failures are retryable',
    (t) async {
      final source = await launch(t, mode: Scenario.slow);
      expect(find.byType(Skeleton), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      final model = health(t);
      expect(find.byType(Skeleton), findsNothing);
      final report = model.log.report;
      final pending = model.feed.refresh();
      await t.pump();
      expect(model.log.report, same(report));
      expect(find.text('CPU usage'), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
      await t.pump(const Duration(seconds: 3));
      await pending;
      await t.pumpAndSettle();
      source.scenario = Scenario.failure;
      await model.feed.refresh();
      await t.pumpAndSettle();
      expect(find.textContaining('Last known values from'), findsOneWidget);
      expect(find.text('Health status unknown'), findsOneWidget);
      expect(model.log.stale, isTrue);
      source.scenario = Scenario.normal;
      await tap(t, find.text('Retry'));
      expect(model.log.stale, isFalse);
    },
  );

  testWidgets('a failed first request has no invented performance history', (
    t,
  ) async {
    await launch(t, mode: Scenario.failure);
    expect(health(t).pending, isFalse);
    expect(find.byType(Skeleton), findsNothing);
    await tab(t, HealthTab.performance);
    expect(find.text('No performance history'), findsOneWidget);
    await tap(t, find.text('Run diagnostics'));
    expect(health(t).run!.passed, isFalse);
  });

  testWidgets(
    'compact French, Fahrenheit and reduced motion work on each page and service',
    (t) async {
      final settings = SettingsController()
        ..set(Pref.language, 'fr')
        ..set(Pref.size, 130)
        ..set(Pref.theme, 'dark')
        ..set(Pref.temperature, '°F')
        ..set(Pref.reduceMotion, true);
      await launch(t, settings: settings, mode: Scenario.partial);
      t.view.physicalSize = const Size(370, 720);
      await t.pumpAndSettle();
      expect(Theme.of(page(t)).brightness, Brightness.dark);
      expect(MediaQuery.disableAnimationsOf(page(t)), isTrue);
      expect(find.text('Performances dégradées'), findsOneWidget);
      expect(find.textContaining('°F'), findsOneWidget);
      await tap(t, find.text('Lancer le diagnostic'));
      final model = health(t);
      for (final value in HealthTab.values) {
        await tab(t, value);
        expect(t.takeException(), isNull);
      }
      for (final c in Component.values) {
        model.inspect(c);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: c.label);
      }
    },
  );
}
