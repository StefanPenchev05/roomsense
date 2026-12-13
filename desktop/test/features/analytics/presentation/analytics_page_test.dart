import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/analytics/application/history_report.dart';
import 'package:roomsense/features/analytics/domain/history_range.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/analytics/presentation/analytics_page.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_plot.dart';

Finder within(Type type, String label) =>
    find.descendant(of: find.byType(type), matching: find.text(label));

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> choose(
  WidgetTester tester,
  String hint,
  List<String> options,
) async {
  await tap(tester, find.byTooltip(hint));
  for (final option in options) {
    await tap(tester, within(MenuItemButton, option));
  }
}

Future<void> simulate(WidgetTester tester, String scenario) async {
  await tap(tester, find.byTooltip('Simulation scenarios'));
  await tap(tester, find.text(scenario).last);
}

Future<AnalyticsController> launch(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1360, 1080);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RoomSenseApp.simulated());
  await tester.pumpAndSettle();
  await tap(tester, within(Sidebar, 'Analytics'));
  return AnalyticsScope.of(tester.element(find.byType(AnalyticsPage)));
}

void main() {
  testWidgets(
    'room, metric and window controls retain the shared acquisition across navigation',
    (tester) async {
      final model = await launch(tester);
      final scope = OverviewScope.of(
        tester.element(find.byType(AnalyticsPage)),
      );
      expect(model.feed, same(scope.controller.feed));
      await choose(tester, 'Compare rooms', [
        'Conference A',
        'Lab 204',
        'Done',
      ]);
      await choose(tester, 'Measurement', ['Humidity']);
      await choose(tester, 'Date range', ['Last 7 days']);
      expect(model.roomIds, {'room-1', 'room-3'});
      expect(model.range.period, Period.week);
      expect(model.metric, Metric.humidity);
      expect(model.report!.traces, hasLength(2));
      expect(find.text('Change'), findsNothing);
      final report = model.report;
      await choose(tester, 'Chart interval', ['6 hour mean']);
      expect(model.resolution, Resolution.sixHours);
      expect(model.report, same(report));
      await tap(tester, within(Sidebar, 'Live monitoring'));
      await tap(tester, within(Sidebar, 'Analytics'));
      expect(find.text('Humidity trends'), findsOneWidget);
      expect(find.text('2 rooms'), findsOneWidget);
      await tap(tester, find.byTooltip('Reset filters'));
      expect(model.roomIds, isEmpty);
      expect(model.metric, Metric.temperature);
      expect(model.range.period, Period.day);
    },
  );

  testWidgets(
    'selecting custom dates limits the report to local calendar days',
    (tester) async {
      final model = await launch(tester);
      final yesterday = DateUtils.addDaysToDate(
        model.report!.snapshot.syncedAt,
        -1,
      );
      await choose(tester, 'Date range', ['Custom dates…']);
      final day = find.text(yesterday.day.toString()).hitTestable().last;
      await tap(tester, day);
      await tap(tester, day);
      await tap(tester, find.text('Apply'));
      expect(model.range.days, (yesterday, yesterday));
      expect(
        model.report!.times.every((t) => DateUtils.isSameDay(t, yesterday)),
        isTrue,
      );
      expect(model.report!.times, isNotEmpty);
    },
  );

  testWidgets(
    'inspect averaged points, page through raw values and isolate critical readings',
    (tester) async {
      await launch(tester);
      await tap(tester, find.byType(TelemetryPlot));
      expect(find.textContaining('Interval ending'), findsOneWidget);
      await tap(tester, find.byTooltip('Older readings'));
      expect(find.textContaining('10–'), findsOneWidget);
      await tap(tester, find.byTooltip('Close readings'));
      await choose(tester, 'Measurement', ['CO₂']);
      await tap(tester, find.text('View readings'));
      await choose(tester, 'Filter by condition', ['Critical']);
      expect(find.text('RS-01 · CO2-01'), findsWidgets);
      expect(find.text('RS-03 · CO2-03'), findsNothing);
      await tap(tester, find.byTooltip('Close readings'));
      await choose(tester, 'Chart interval', ['Raw readings']);
      await tap(tester, find.byType(TelemetryPlot));
      expect(find.text('CO₂ readings'), findsOneWidget);
      expect(find.textContaining('Interval ending'), findsNothing);
    },
  );

  testWidgets(
    'unsupported channels, cached readings, empty states and request retry remain actionable',
    (tester) async {
      final model = await launch(tester);
      await choose(tester, 'Measurement', ['Noise']);
      await choose(tester, 'Compare rooms', ['Lounge', 'Done']);
      expect(find.textContaining('No noise sensor'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Export CSV'),
            )
            .onPressed,
        isNull,
      );
      await tap(tester, find.text('Reset filters'));
      final last = model.report!.times.last;
      await simulate(tester, 'Server offline');
      expect(find.textContaining('Showing saved history'), findsOneWidget);
      expect(model.report!.times.last, last);
      await tap(tester, find.text('Retry'));
      expect(model.report!.snapshot.online, isTrue);
      await simulate(tester, 'No rooms');
      expect(find.text('No rooms registered'), findsOneWidget);
      await simulate(tester, 'No devices');
      expect(find.text('No registered devices'), findsOneWidget);
      await simulate(tester, 'Request error');
      expect(find.text('Couldn’t load history'), findsOneWidget);
      await tap(tester, find.text('Retry'));
      expect(find.text('Room comparison'), findsOneWidget);
    },
  );

  testWidgets(
    'CSV cancellation is silent, failure is recoverable and success uses the selected snapshot',
    (tester) async {
      final feed = TelemetryFeed(SimulatedTelemetryRepository());
      addTearDown(feed.dispose);
      final calls = <HistoryReport>[];
      final model = AnalyticsController(
        feed,
        refresh: feed.refresh,
        save: (report) async {
          calls.add(report);
          if (calls.length == 1) return null;
          if (calls.length == 2) throw StateError('write failed');
          return '/tmp/export.csv';
        },
      );
      addTearDown(model.dispose);
      await feed.refresh();
      model.select(rooms: {'room-1'}, metric: Metric.co2);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnalyticsScope(notifier: model, child: const AnalyticsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Export CSV'));
      expect(find.byType(SnackBar), findsNothing);
      await tap(tester, find.text('Export CSV'));
      expect(find.textContaining('Couldn’t save the CSV'), findsOneWidget);
      await tap(tester, find.text('Export CSV'));
      expect(find.textContaining('rows to /tmp/export.csv'), findsOneWidget);
      expect(calls, hasLength(3));
      expect(calls.every((v) => identical(v, model.report)), isTrue);
      expect(calls.last.traces.single.room.name, 'Conference A');
    },
  );

  testWidgets('dark mode adapts to narrow desktop windows and larger text', (
    tester,
  ) async {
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
  });
}
