import 'dart:io';
import 'dart:isolate';

import 'package:intl/date_symbol_data_local.dart';
import 'package:roomsense/features/analytics/infrastructure/save_history_csv.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/analytics/application/history_csv.dart';
import 'package:roomsense/features/analytics/application/history_report.dart';
import 'package:roomsense/features/analytics/domain/history_range.dart';
import 'package:roomsense/features/settings/application/notification_policy.dart';
import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/settings/infrastructure/local_preferences.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';

void main() {
  testWidgets(
    'manual refresh marks the same snapshot outdated after five minutes',
    (tester) async {
      var now = DateTime.utc(2026, 12, 1, 12);
      final source = SimulatedTelemetryRepository(clock: () => now);
      final feed = TelemetryFeed(source, clock: () => now);
      addTearDown(feed.dispose);
      feed.configure(
        auto: false,
        retry: true,
        limit: const Duration(seconds: 10),
      );
      feed.start();
      await tester.pump();
      final data = feed.snapshot!;
      now = now.add(staleAfter);
      await tester.pump(staleAfter);
      expect(feed.snapshot, same(data));
      expect(feed.observedAt.difference(data.syncedAt), staleAfter);
      await feed.refresh();
      expect(feed.snapshot!.syncedAt, now);
      expect(feed.snapshot, isNot(same(data)));
    },
  );

  setUpAll(initializeDateFormatting);
  const defaults = Preferences();
  group('Local settings', () {
    late Directory directory;
    LocalPreferences store() =>
        LocalPreferences(directory: () async => directory);
    setUp(
      () async =>
          directory = await Directory.systemTemp.createTemp('roomsense-test-'),
    );
    tearDown(() async => directory.delete(recursive: true));

    test(
      'first run, rapid changes, reopening and resets use the same file',
      () async {
        final first = await SettingsController.restore(store());
        expect(first.value.toJson(), {'version': 1});
        first
          ..set(Pref.language, 'fr')
          ..set(Pref.theme, 'dark')
          ..set(Pref.temperature, '°F')
          ..set(Pref.name, 'Élodie')
          ..set(Pref.theme, 'light');
        await first.saved;
        expect(first.state, SaveState.saved);
        first.dispose();

        final second = await SettingsController.restore(store());
        expect(second.value.get(Pref.theme), 'light');
        expect(second.value.get(Pref.name), 'Élodie');
        expect(second.value.get(Pref.temperature), '°F');
        second.reset(SettingsGroup.appearance);
        await second.saved;
        second.dispose();
        final third = await SettingsController.restore(store());
        expect(third.value.get(Pref.theme), 'system');
        expect(third.value.get(Pref.language), 'fr');
        third.reset();
        await third.saved;
        expect((await store().read()), defaults.toJson());
        third.dispose();
      },
    );

    test('malformed files and partial corruption have safe defaults', () async {
      await store().write({
        'version': 1,
        'size': '130',
        'refresh': -2,
        'extra': true,
        'theme': 'dark',
        'address': 'http://a:p@host',
      });
      final restored = await SettingsController.restore(store());
      expect(restored.state, SaveState.recovered);
      expect(restored.value.toJson(), {'version': 1, 'theme': 'dark'});
      final file = directory.listSync().whereType<File>().single;
      for (final data in ['[]', '{', '{"version": 88}']) {
        await file.writeAsString(data);
        final loaded = await SettingsController.restore(store());
        expect(loaded.state, SaveState.recovered);
        expect(loaded.value.toJson(), defaults.toJson());
      }
    });

    test(
      'unavailable storage keeps changes in memory until retry succeeds',
      () async {
        bool unavailable = true;
        final broken = LocalPreferences(
          directory: () async {
            if (unavailable) throw const FileSystemException();
            return directory;
          },
        );
        final controller = await SettingsController.restore(broken);
        expect(controller.state, SaveState.unavailable);
        controller.set(Pref.reconnect, false);
        await controller.saved;
        expect(controller.state, SaveState.failed);
        expect(controller.value.get(Pref.reconnect), false);
        unavailable = false;
        controller.retry();
        await controller.saved;
        expect(controller.state, SaveState.saved);
        expect((await store().read())!['reconnect'], false);
      },
    );
  });

  test(
    'only valid settings and credential-free API addresses can be applied',
    () {
      expect(Pref.all.map((key) => key.id).toSet().length, Pref.all.length);
      for (final key in Pref.all) {
        expect(key.accepts(key.initial), isTrue, reason: key.id);
      }
      for (final address in [
        'file:///private',
        'http://',
        'https://:99',
        'https://@a',
        'http://host:0',
        'https://host:65536',
        'http://host:',
        'http://h?token=abc',
        'http://host#abc',
        'http://a b',
        'http://x..y',
        'https://user:pw@example.org',
      ]) {
        expect(validAddress(address), isFalse, reason: address);
      }
      expect(validAddress('http://[::1]:8080/api'), isTrue);
      expect(validAddress('https://api.roomsense.local/v1/'), isTrue);
      expect(() => defaults.withValue(Pref.timeout, -1), throwsArgumentError);
    },
  );

  test(
    'units distinguish deltas and absolute values, keeping raw thresholds',
    () {
      final format = DisplayFormat(
        defaults.withValue(Pref.temperature, '°F').withValue(Pref.decimals, 2),
        french: true,
      );
      const metric = Metric.temperature;
      expect(format.format(metric, 26), '78,80°F');
      expect(format.format(metric, 2, difference: true), '3,60°F');
      expect(format.format(metric, -0.00001, difference: true), '0,00°F');
      expect(format.format(Metric.humidity, 40), '40,00%');
      expect(metric.evaluate(26), Condition.warning);
      expect(metric.unit, '°C');
    },
  );

  test('regional clock and calendar ranges resolve the selected time zone', () {
    final prefs = defaults
        .withValue(Pref.zone, 'UTC')
        .withValue(Pref.time, '12')
        .withValue(Pref.date, 'yyyy-MM-dd');
    final display = DisplayFormat(prefs);
    expect(
      display.timestamp(DateTime.utc(2026, 1, 2)),
      '2026-01-02 · 12:00:00 AM',
    );
    expect(display.clock(DateTime.utc(2026, 1, 2, 12, 30)), '12:30 PM');
    final lux = DisplayFormat(
      prefs
          .withValue(Pref.time, '24')
          .withValue(Pref.zone, 'Europe/Luxembourg'),
    );
    expect(
      lux.timestamp(DateTime.utc(2026, 3, 29, 23)),
      '2026-03-30 · 01:00:00',
    );
    final day = DateTime(2026, 3, 29);
    final span = HistoryRange.calendar(
      day,
      day,
    ).resolve(DateTime.utc(2026, 5), lux);
    expect(
      span.end.difference(span.start) + const Duration(microseconds: 1),
      const Duration(hours: 23),
    );
  });

  test(
    'export options only affect output, gaps and header are optional',
    () async {
      final data = await SimulatedTelemetryRepository(
        clock: () => DateTime.utc(2026, 6, 12, 12),
      ).fetch();
      HistoryReport report(Metric metric, String room) => HistoryReport(
        data,
        metric: metric,
        range: const HistoryRange.rolling(Period.hour),
        roomIds: {room},
      );
      final temperature = report(Metric.temperature, 'room-1');
      final prefs = defaults
          .withValue(Pref.zone, 'UTC')
          .withValue(Pref.date, 'yyyy-MM-dd')
          .withValue(Pref.temperature, '°F')
          .withValue(Pref.decimals, 2)
          .withValue(Pref.csvHeader, false)
          .withValue(Pref.csvGaps, false)
          .withValue(Pref.csvDisplay, true)
          .withValue(Pref.csvRegional, true)
          .withValue(Pref.delimiter, ';');
      final display = DisplayFormat(prefs, french: true);
      final row = historyCsv(temperature, display).first;
      final output = await Directory.systemTemp.createTemp('roomsense-csv-');
      addTearDown(() => output.delete(recursive: true));
      final file = File('${output.path}/regional.csv');
      await Isolate.run(() => writeHistoryCsv(temperature, file, display));
      expect(await file.readAsString(), startsWith(row));
      expect(row, startsWith('"2026-06-12'));
      expect(row, contains(RegExp(r';temperature;°F;\d+\.\d{2};')));
      expect(historyCsv(temperature).first, startsWith('timestamp_utc,'));
      expect(historyCsv(temperature).last, contains(',temperature,°C,'));
      final noise = report(Metric.noise, 'room-4');
      expect(historyCsv(noise, display).length, lessThan(noise.slots));
      expect(historyCsv(noise).length, noise.slots + 1);
    },
  );

  test('notification policy combines categories, quiet mode, severity and delivery', () {
    for (final type in Notice.values) {
      Delivery deliver(Setting<bool> option, bool value) =>
          notificationDelivery(defaults.withValue(option, value), type, 2);
      expect(deliver(Pref.enabled, false), Delivery.disabled);
      expect(deliver(Pref.quiet, true), Delivery.quiet);
      expect(deliver(type.option, false), Delivery.filtered);
      expect(deliver(Pref.sound, true), Delivery.desktopSound);
      expect(deliver(Pref.desktop, false), Delivery.inApp);
      expect(notificationDelivery(defaults, type, 0), Delivery.filtered);
      expect(notificationDelivery(defaults, type, 1), Delivery.desktop);
    }
  });

  testWidgets('manual mode, timeouts and retry obey connection preferences', (
    tester,
  ) async {
    final source = SimulatedTelemetryRepository();
    final feed = TelemetryFeed(source);
    addTearDown(feed.dispose);
    void configure(bool auto, bool retry) => feed.configure(
      auto: auto,
      retry: retry,
      limit: const Duration(seconds: 1),
    );
    configure(false, false);
    feed.start();
    await tester.pump();
    final initial = feed.snapshot;
    expect(initial, isNotNull);
    source.scenario = Scenario.slow;
    await tester.pump(const Duration(minutes: 1));
    expect(feed.snapshot, same(initial));
    expect(feed.loading, isFalse);
    feed.refresh();
    await tester.pump(const Duration(seconds: 2));
    expect(feed.timedOut, isTrue);
    expect(feed.snapshot, same(initial));
    source.scenario = Scenario.live;
    configure(true, false);
    await tester.pump(feed.interval);
    expect(feed.failed, isTrue);
    configure(true, true);
    await tester.pump(feed.interval);
    expect(feed.failed, isFalse);
    expect(feed.snapshot, isNot(same(initial)));
    expect(feed.lastSync, isNotNull);
  });
}
