import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/monitoring/application/monitoring_report.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_page.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/monitoring/presentation/widgets/comparison_card.dart';
import 'package:roomsense/features/monitoring/presentation/widgets/recent_readings.dart';
import 'package:roomsense/features/overview/presentation/overview_page.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_plot.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

Finder within(Type type, String label) =>
    find.descendant(of: find.byType(type), matching: find.text(label));
Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<MonitoringController> launch(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1360, 960);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RoomSenseApp.simulated());
  await tester.pumpAndSettle();
  await tap(tester, within(Sidebar, 'Live monitoring'));
  return MonitoringScope.of(tester.element(find.byType(MonitoringPage)));
}

Future<void> choose(
  WidgetTester tester,
  String hint,
  List<String> items,
) async {
  await tap(tester, find.byTooltip(hint));
  for (final name in items) {
    await tap(tester, within(MenuItemButton, name));
  }
}

Future<void> simulate(WidgetTester tester, String mode) async {
  await tap(tester, find.byTooltip('Simulation scenarios'));
  await tap(tester, find.text(mode).last);
}

void main() {
  testWidgets(
    'multi-room, measurement, device and sensor filters stay compatible',
    (tester) async {
      final model = await launch(tester);
      expect(find.byType(ComparisonCard), findsNWidgets(4));
      await choose(tester, 'Filter rooms', ['Conference A', 'Lab 204', 'Done']);
      expect(model.roomIds, {'room-1', 'room-3'});
      expect(model.report!.groups[Metric.co2]!.length, 2);
      await choose(tester, 'Filter measurements', ['Humidity', 'CO₂', 'Done']);
      expect(find.byType(ComparisonCard), findsNWidgets(2));
      await tap(tester, find.text('30m'));
      expect(model.window, Window.thirty);
      await choose(tester, 'Filter devices', ['RS-05 · Lab 204']);
      expect(model.report!.groups.keys, isNot(contains(Metric.noise)));
      await choose(tester, 'Filter sensors', ['RH-05 · Humidity · Lab 204']);
      expect(find.byType(ComparisonCard), findsOneWidget);
      expect(model.report!.recent.first.trace.sensorId, 'RH-05');
      await tap(tester, find.byTooltip('Reset filters'));
      expect(model.filtered, isFalse);
      await choose(tester, 'Filter devices', ['RS-12 · Lounge']);
      expect(find.text('No supported measurements'), findsOneWidget);
      await tap(tester, find.text('Reset filters'));
      expect(find.byType(ComparisonCard), findsNWidgets(4));
    },
  );

  testWidgets(
    'pause, step, resume and navigation share the Overview acquisition',
    (tester) async {
      final model = await launch(tester);
      await choose(tester, 'Refresh interval', ['Every 10 seconds']);
      expect(model.feed.interval, const Duration(seconds: 10));
      await tap(tester, find.text('Pause'));
      expect(find.text('Paused'), findsOneWidget);
      final frame = model.report;
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(model.report, same(frame));
      expect(model.feed.snapshot, isNot(same(frame!.snapshot)));
      await tap(tester, find.byTooltip('Refresh readings'));
      expect(model.report!.snapshot, same(model.feed.snapshot));
      expect(model.paused, isTrue);
      await tap(tester, find.text('Resume'));
      expect(model.paused, isFalse);
      await tap(tester, within(Sidebar, 'Overview'));
      final overview = OverviewScope.of(
        tester.element(find.byType(OverviewPage)),
      ).controller;
      expect(overview.report!.snapshot, same(model.report!.snapshot));
      expect(model.feed.interval, const Duration(seconds: 30));
      await tap(tester, within(Sidebar, 'Live monitoring'));
      expect(model.feed.interval, const Duration(seconds: 10));
    },
  );

  testWidgets(
    'plot keyboard navigation, thresholds and time-specific inspection',
    (tester) async {
      await launch(tester);
      await tap(tester, find.byTooltip('Humidity thresholds'));
      expect(within(Dialog, 'Thresholds (%)'), findsOneWidget);
      expect(within(Dialog, '30 to < 60'), findsOneWidget);
      expect(within(Dialog, 'Lab 204 · RH-05'), findsOneWidget);
      await tap(tester, find.byTooltip('Close inspection'));
      await tap(tester, find.byType(TelemetryPlot).first);
      expect(within(Dialog, 'Temperature reading'), findsOneWidget);
      expect(within(Dialog, 'Last received'), findsOneWidget);
      expect(within(Dialog, 'Period average'), findsOneWidget);
      await tap(tester, find.byTooltip('Close inspection'));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(within(Dialog, 'Temperature reading'), findsOneWidget);
    },
  );

  testWidgets(
    'recent readings can isolate and inspect violations and missing sensors',
    (tester) async {
      await launch(tester);
      await choose(tester, 'Filter recent readings', ['Critical']);
      expect(within(RecentReadings, 'CO2-01'), findsWidgets);
      expect(within(RecentReadings, 'RS-05'), findsNothing);
      await tap(tester, within(RecentReadings, 'CO2-01').first);
      expect(within(Dialog, 'Critical'), findsWidgets);
      expect(within(Dialog, 'RS-01'), findsOneWidget);
      await tap(tester, find.byTooltip('Close inspection'));
      await choose(tester, 'Filter recent readings', ['Unavailable']);
      expect(within(RecentReadings, 'Device offline'), findsOneWidget);
      expect(within(RecentReadings, 'Unsupported'), findsOneWidget);
    },
  );

  testWidgets(
    'simulation scenarios remain actionable in monitoring and Overview',
    (tester) async {
      final model = await launch(tester);
      await simulate(tester, 'Sensor issues');
      expect(within(ComparisonCard, 'Missing'), findsOneWidget);
      expect(within(ComparisonCard, 'Outdated'), findsOneWidget);
      expect(within(ComparisonCard, 'Sensor failure'), findsOneWidget);
      await simulate(tester, 'Server offline');
      expect(find.textContaining('Raspberry Pi offline.'), findsOneWidget);
      expect(find.text('Live'), findsNothing);
      await tap(tester, within(Sidebar, 'Overview'));
      expect(find.textContaining('Raspberry Pi offline.'), findsOneWidget);
      await tap(tester, within(Sidebar, 'Live monitoring'));
      await tap(tester, find.text('Retry'));
      expect(model.report!.cached, isFalse);
      await simulate(tester, 'Backend disconnected');
      expect(find.textContaining('Backend disconnected.'), findsOneWidget);
      await simulate(tester, 'No rooms');
      expect(find.text('No rooms registered'), findsOneWidget);
      await simulate(tester, 'No devices');
      expect(find.text('No registered devices'), findsOneWidget);
      await simulate(tester, 'Request error');
      expect(find.text('Couldn’t load readings'), findsOneWidget);
      await tap(tester, find.text('Retry'));
      expect(find.byType(ComparisonCard), findsNWidgets(4));
      await tap(tester, find.byTooltip('Simulation scenarios'));
      await tester.tap(find.text('Slow connection'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Connecting to sensors…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(ComparisonCard), findsNWidgets(4));
    },
  );

  testWidgets(
    'layouts adapt to narrow desktop windows, dark mode and larger text',
    (tester) async {
      await launch(tester);
      await tap(tester, find.byTooltip('Switch to dark mode'));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.4, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final width in [1200.0, 840.0, 620.0, 370.0, 320.0]) {
          tester.view.physicalSize = Size(width, 620);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$width at $scale');
        }
      }
    },
  );
}
