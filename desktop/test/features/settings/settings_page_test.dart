import 'dart:io';

import 'package:roomsense/features/settings/infrastructure/local_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/app/navigation/sidebar.dart';
import 'package:roomsense/app/navigation/toolbar.dart';
import 'package:roomsense/app/roomsense_app.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/settings/presentation/settings_page.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/settings_services.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> navigate(WidgetTester tester, String label) => tap(
  tester,
  find.descendant(of: find.byType(Sidebar), matching: find.text(label)),
);
Future<void> category(WidgetTester tester, SettingsGroup group) =>
    tap(tester, find.byKey(ValueKey(group)));

Future<SettingsController> launch(
  WidgetTester tester, [
  SettingsController? initial,
]) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1360, 1024);
  addTearDown(tester.view.reset);
  final settings = initial ?? SettingsController();
  addTearDown(settings.dispose);
  await tester.pumpWidget(RoomSenseApp.simulated(settings: settings));
  await tester.pumpAndSettle();
  await navigate(tester, 'Settings');
  return settings;
}

BuildContext page(WidgetTester tester) =>
    tester.element(find.byType(SettingsPage));

void main() {
  testWidgets(
    'a fresh app restores display and monitoring preferences before the first frame',
    (tester) async {
      final folder = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('roomsense-restart-'),
      ))!;
      addTearDown(() => folder.delete(recursive: true));
      Future<SettingsController> restore() => SettingsController.restore(
        LocalPreferences(directory: () async => folder),
      );
      final first = (await tester.runAsync(restore))!;
      await launch(tester, first);
      await tester.runAsync(() async {
        first
          ..set(Pref.theme, 'dark')
          ..set(Pref.language, 'fr')
          ..set(Pref.temperature, '°F')
          ..set(Pref.automatic, false);
        await first.saved;
      });
      await tester.pumpWidget(const SizedBox.shrink());
      final restored = (await tester.runAsync(restore))!;
      addTearDown(restored.dispose);
      await tester.pumpWidget(RoomSenseApp.simulated(settings: restored));
      await tester.pumpAndSettle();
      expect(find.text('État des salles'), findsOneWidget);
      expect(find.textContaining('°F', findRichText: true), findsWidgets);
      final context = tester.element(find.text('État des salles'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(OverviewScope.of(context).controller.feed.automatic, isFalse);
    },
  );

  testWidgets(
    'compact settings keep categories reachable at the largest text size',
    (tester) async {
      await launch(tester, SettingsController()..set(Pref.size, 130));
      tester.view.physicalSize = const Size(680, 600);
      await tester.pumpAndSettle();
      for (final group in [
        SettingsGroup.connection,
        SettingsGroup.notifications,
        SettingsGroup.region,
      ]) {
        await tap(tester, find.byTooltip('Settings category'));
        await tap(tester, find.text(group.label).last);
        expect(find.text(group.label), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'all categories fill the workspace after entering and leaving fullscreen',
    (tester) async {
      final settings = await launch(tester);
      for (final size in [const Size(1728, 1084), const Size(1200, 680)]) {
        tester.view.physicalSize = size;
        settings.set(Pref.theme, size.width > 1500 ? 'dark' : 'light');
        await tester.pumpAndSettle();
        final toolbar = tester.getRect(find.byType(WorkspaceToolbar));
        final expected = Rect.fromLTRB(
          toolbar.left,
          toolbar.bottom,
          toolbar.right,
          size.height,
        );
        for (final group in SettingsGroup.values) {
          await category(tester, group);
          expect(
            tester.getRect(find.byType(SettingsPage)),
            expected,
            reason: group.name,
          );
          expect(
            tester.getRect(find.text('Reset all settings')).top,
            lessThan(toolbar.bottom + 65),
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'system appearance follows the host, explicit theme and motion take effect immediately',
    (tester) async {
      final settings = await launch(tester);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(Theme.of(page(tester)).brightness, Brightness.dark);
      await tap(tester, find.byKey(const ValueKey('theme-light')));
      expect(Theme.of(page(tester)).brightness, Brightness.light);
      await tap(tester, find.byKey(const ValueKey('reduceMotion')));
      expect(MediaQuery.disableAnimationsOf(page(tester)), isTrue);
      await tap(tester, find.byKey(const ValueKey('size')));
      await tap(tester, find.text('Extra large'));
      expect(MediaQuery.textScalerOf(page(tester)).scale(10), closeTo(13, .01));
      settings.set(Pref.language, 'fr');
      await tester.pumpAndSettle();
      expect(find.text('Accessibilité'), findsOneWidget);
      await navigate(tester, 'Vue d’ensemble');
      expect(find.text('État des salles'), findsOneWidget);
    },
  );

  testWidgets(
    'category reset can be cancelled and all settings reset requires confirmation',
    (tester) async {
      final settings = await launch(
        tester,
        SettingsController()..set(Pref.theme, 'dark'),
      );
      await category(tester, SettingsGroup.measurements);
      await tap(tester, find.byKey(const ValueKey('temperature')));
      await tap(tester, find.text('Fahrenheit (°F)'));
      await tap(tester, find.text('Reset category'));
      await tap(tester, find.text('Cancel'));
      expect(settings.value.get(Pref.temperature), '°F');
      await tap(tester, find.text('Reset category'));
      await tap(tester, find.text('Reset'));
      expect(settings.value.get(Pref.temperature), '°C');
      expect(settings.value.get(Pref.theme), 'dark');
      await tap(tester, find.text('Reset all settings'));
      expect(settings.value.get(Pref.theme), 'dark');
      await tap(tester, find.text('Reset'));
      expect(settings.value.toJson(), const Preferences().toJson());
    },
  );

  testWidgets(
    'saved monitoring defaults reach all three views and preserve temporary selections',
    (tester) async {
      final settings = await launch(
        tester,
        SettingsController()
          ..set(Pref.room, 'room-2')
          ..set(Pref.metric, 'humidity')
          ..set(Pref.liveMetric, 'co2')
          ..set(Pref.overviewPeriod, 'hour')
          ..set(Pref.historyPeriod, 'week')
          ..set(Pref.refresh, 60)
          ..set(Pref.livePeriod, 30)
          ..set(Pref.liveRefresh, 15),
      );
      final context = page(tester);
      final overview = OverviewScope.of(context).controller;
      final live = MonitoringScope.of(context);
      final history = AnalyticsScope.of(context);
      expect(overview.room?.id, 'room-2');
      expect(overview.metric, Metric.humidity);
      expect(overview.period, Period.hour);
      expect(history.roomIds, {'room-2'});
      expect(history.metric, Metric.humidity);
      expect(history.range.period, Period.week);
      expect(live.roomIds, {'room-2'});
      expect(live.metrics, {Metric.co2});
      expect(live.window.minutes, 30);
      expect(live.interval.inSeconds, 15);
      expect(overview.feed.interval.inSeconds, 60);
      overview.selectPeriod(Period.day);
      live.selectRooms({'room-1'});
      settings
        ..set(Pref.theme, 'dark')
        ..set(Pref.automatic, false);
      await tester.pumpAndSettle();
      expect(overview.period, Period.day);
      expect(live.roomIds, {'room-1'});
      expect(overview.feed.automatic, isFalse);
      settings.set(Pref.room, 'room-3');
      await tester.pumpAndSettle();
      expect(live.roomIds, {'room-3'});
      expect(overview.room?.id, 'room-3');
      expect(history.roomIds, {'room-3'});
    },
  );

  testWidgets(
    'the same Fahrenheit selection is visible throughout the three data views',
    (tester) async {
      final settings = await launch(tester);
      settings
        ..set(Pref.temperature, '°F')
        ..set(Pref.decimals, 2)
        ..set(Pref.automatic, false);
      await tester.pumpAndSettle();
      for (final label in ['Overview', 'Live monitoring', 'Analytics']) {
        await navigate(tester, label);
        expect(
          find.textContaining(RegExp(r'\d+\.\d{2}°F'), findRichText: true),
          findsWidgets,
          reason: label,
        );
        expect(
          find.textContaining('°C', findRichText: true),
          findsNothing,
          reason: label,
        );
      }
      expect(find.byTooltip('Refresh readings'), findsOneWidget);
    },
  );

  testWidgets(
    'invalid edits cannot be tested and preferences work while disconnected',
    (tester) async {
      final settings = await launch(tester);
      await category(tester, SettingsGroup.connection);
      final address = find.byKey(const ValueKey('address'));
      await tester.enterText(address, 'file://host');
      await tester.pumpAndSettle();
      expect(find.textContaining('Use an HTTP'), findsOneWidget);
      expect(settings.value.get(Pref.address), Pref.address.initial);
      await tester.enterText(address, 'https://room.invalid/api');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Apply'));
      await tap(tester, find.text('Test connection'));
      expect(find.text('Address unavailable in simulation'), findsOneWidget);
      final feed = SettingsServices.of(page(tester)).feed;
      expect(feed.failed, isTrue);
      await category(tester, SettingsGroup.account);
      await tester.enterText(find.byKey(const ValueKey('name')), 'Ada');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Apply'));
      expect(settings.value.get(Pref.name), 'Ada');
      await category(tester, SettingsGroup.connection);
      await tap(tester, find.text('Reset category'));
      await tap(tester, find.text('Reset'));
      expect(feed.failed, isFalse);
      expect(settings.value.get(Pref.name), 'Ada');
      await tap(tester, find.text('Test connection'));
      expect(find.text('Simulated connection successful'), findsOneWidget);
    },
  );

  testWidgets('blocking notification delivery keeps recorded incidents', (
    tester,
  ) async {
    await launch(tester);
    final overview = OverviewScope.of(page(tester)).controller;
    final recorded = overview.report!.alerts;
    expect(recorded, isNotEmpty);
    await category(tester, SettingsGroup.notifications);
    await tap(tester, find.byKey(const ValueKey('enabled')));
    await tap(tester, find.text('Run test'));
    expect(find.text('Test blocked. Notifications are off.'), findsOneWidget);
    expect(overview.report!.alerts, same(recorded));
  });

  testWidgets(
    'clearing cached charts preserves history and restarting simulation preserves preferences',
    (tester) async {
      final settings = await launch(
        tester,
        SettingsController()..set(Pref.theme, 'dark'),
      );
      await navigate(tester, 'Analytics');
      await navigate(tester, 'Settings');
      await category(tester, SettingsGroup.storage);
      final services = SettingsServices.of(page(tester));
      final data = services.feed.snapshot;
      expect(services.cachedPlots(), greaterThan(0));
      await tap(tester, find.text('Clear cache'));
      await tap(tester, find.text('Clear'));
      expect(services.cachedPlots(), 0);
      expect(services.feed.snapshot, same(data));
      await tap(tester, find.text('Reset simulation'));
      await tap(tester, find.text('Cancel'));
      expect(services.feed.snapshot, same(data));
      await tap(tester, find.text('Reset simulation'));
      await tap(tester, find.text('Reset'));
      expect(services.feed.snapshot, isNot(same(data)));
      expect(settings.value.get(Pref.theme), 'dark');
    },
  );
}
