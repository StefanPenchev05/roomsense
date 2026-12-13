import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/section.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/overview/domain/environment.dart';
import 'package:roomsense/features/overview/presentation/overview_page.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/overview/presentation/widgets/chart.dart';
import 'package:roomsense/features/overview/presentation/widgets/common.dart';
import 'package:roomsense/features/overview/presentation/widgets/metric_tiles.dart';
import 'package:roomsense/features/overview/presentation/widgets/room_list.dart';

Future<void> launch(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1360, 980);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RoomSenseApp.simulated());
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder within(Type type, String label) =>
    find.descendant(of: find.byType(type), matching: find.text(label));

Future<void> scenario(WidgetTester tester, String label) async {
  await tap(tester, find.byTooltip('Simulation scenarios'));
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('filter, chart, history, refresh and theme share one selection', (
    tester,
  ) async {
    await launch(tester);
    final model = OverviewScope.of(tester.element(find.byType(OverviewPage)))
        .controller;
    await tap(tester, within(MetricTiles, 'Humidity'));
    expect(find.text('Humidity trend'), findsOneWidget);
    await tap(tester, find.text('7d'));
    expect(model.period, Period.week);
    await tap(tester, find.byTooltip('Change measurement'));
    await tap(tester, find.text('CO₂').last);
    expect(model.metric, Metric.co2);
    await tap(tester, find.byTooltip('Filter by room'));
    await tap(tester, find.text('Conference A').last);
    expect(model.room?.name, 'Conference A');
    expect(find.text('Active alerts (1)'), findsOneWidget);
    expect(find.text('Device offline'), findsNothing);
    final report = model.report;
    await tap(tester, find.byTooltip('Refresh overview'));
    expect(model.report, isNot(same(report)));
    await tap(tester, find.byTooltip('Switch to dark mode'));
    final trend = tester.widget<TrendPanel>(find.byType(TrendPanel)).trend;
    expect(trend.current, model.room!.sensors[Metric.co2]!.values.last);
    expect(trend.period, Period.week);
    expect(trend.contributors, 1);
    await tap(tester, find.byTooltip('Filter by room'));
    await tap(tester, find.text('All rooms').last);
    expect(model.room, isNull);
    expect(find.text('Active alerts (3)'), findsOneWidget);
  });

  testWidgets('plot responds to clicks, keyboard inspection and Escape', (
    tester,
  ) async {
    await launch(tester);
    final plot = find.bySemanticsLabel(
      RegExp('Use arrow keys to inspect readings'),
    );
    await tester.tap(plot);
    await tester.pumpAndSettle();
    final cursor = find.descendant(
      of: find.byType(TrendPanel),
      matching: find.textContaining(RegExp(r' · [0-9]+\.[0-9]°C')),
    );
    final before = tester.widget<Text>(cursor).data;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(cursor).data, isNot(before));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(cursor, findsNothing);
  });

  testWidgets(
    'rooms and alerts lead to details with device and acknowledgement context',
    (tester) async {
      await launch(tester);
      await tap(tester, find.text('High humidity'));
      expect(within(Dialog, 'Lab 204'), findsOneWidget);
      expect(within(Dialog, 'Acknowledged'), findsOneWidget);
      expect(
        within(Dialog, '2 devices · 2 online · 0 offline'),
        findsOneWidget,
      );
      await tap(tester, find.byTooltip('Close details'));
      await tap(tester, within(RoomList, 'Studio'));
      expect(
        within(Dialog, '2 devices · 1 online · 1 offline'),
        findsOneWidget,
      );
      expect(within(Dialog, 'Device offline'), findsOneWidget);
      await tap(tester, find.text('Show room trends'));
      expect(find.text('Active alerts (1)'), findsOneWidget);
      expect(within(MetricTiles, 'Unavailable'), findsOneWidget);
      await tap(tester, find.text('Devices online'));
      expect(within(Dialog, 'RS-08 · Studio'), findsOneWidget);
      expect(within(Dialog, 'RS-01 · Conference A'), findsNothing);
    },
  );

  testWidgets('all dashboard shortcuts use the existing destinations', (
    tester,
  ) async {
    await launch(tester);
    for (final (label, section) in [
      ('Manage devices', Section.devices),
      ('System health', Section.health),
      ('Analytics', Section.analytics),
      ('View all', Section.alerts),
      ('Manage rooms', Section.rooms),
      ('Live monitoring', Section.monitoring),
    ]) {
      if (section == Section.devices) {
        await tap(tester, find.text('Devices online'));
        expect(
          within(Dialog, '12 devices · 11 online · 1 offline'),
          findsOneWidget,
        );
      }
      if (section == Section.health) {
        await tap(tester, find.text('Raspberry Pi'));
        expect(within(Dialog, 'Every 30 seconds'), findsOneWidget);
      }
      await tap(tester, within(LinkButton, label));
      expect(find.byWidget(section.page), findsOneWidget);
      await tap(tester, within(Sidebar, 'Overview'));
    }
  });

  testWidgets(
    'simulation exposes connection, sensor and empty states, with retry',
    (tester) async {
      await launch(tester);
      await scenario(tester, 'Healthy building');
      expect(find.text('No active alerts'), findsOneWidget);
      await scenario(tester, 'Sensor issues');
      expect(find.text('CO₂ unavailable'), findsOneWidget);
      expect(find.text('Humidity outdated'), findsOneWidget);
      await scenario(tester, 'Server offline');
      expect(find.textContaining('Raspberry Pi offline.'), findsOneWidget);
      await scenario(tester, 'Backend disconnected');
      expect(find.textContaining('Backend disconnected.'), findsOneWidget);
      await tap(tester, find.text('Retry'));
      expect(find.textContaining('Backend disconnected.'), findsNothing);
      expect(find.text('Connected'), findsOneWidget);
      await scenario(tester, 'No devices');
      expect(find.byType(MetricTiles), findsNothing);
      expect(find.text('No registered devices'), findsOneWidget);
      await scenario(tester, 'No rooms');
      expect(find.text('No rooms registered'), findsOneWidget);
      await scenario(tester, 'Request error');
      expect(find.text('Couldn’t load the overview'), findsOneWidget);
      await tap(tester, find.text('Retry'));
      expect(find.text('Active alerts (3)'), findsOneWidget);
      await tap(tester, find.byTooltip('Simulation scenarios'));
      await tester.tap(find.text('Slow connection'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Syncing measurements…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Room health'), findsOneWidget);
    },
  );

  testWidgets('narrow layouts keep details accessible with larger text', (
    tester,
  ) async {
    await launch(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final size in [
      const Size(1024, 700),
      const Size(640, 600),
      const Size(375, 640),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tap(tester, within(RoomList, 'Lounge'));
    expect(within(Dialog, 'Unsupported'), findsOneWidget);
    await tap(tester, find.byTooltip('Close details'));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
