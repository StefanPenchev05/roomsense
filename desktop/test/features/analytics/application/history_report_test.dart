import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/analytics/application/history_csv.dart';
import 'package:roomsense/features/analytics/application/history_report.dart';
import 'package:roomsense/features/analytics/domain/history_range.dart';
import 'package:roomsense/features/analytics/infrastructure/save_history_csv.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

void main() {
  late DateTime now;
  late SimulatedTelemetryRepository repository;
  setUp(() {
    now = DateTime(2026, 12, 13, 14);
    repository = SimulatedTelemetryRepository(clock: () => now);
  });

  HistoryReport report(
    Snapshot data, {
    Metric metric = Metric.temperature,
    Set<String> rooms = const {},
    HistoryRange range = const HistoryRange.rolling(Period.day),
  }) => HistoryReport(data, metric: metric, range: range, roomIds: rooms);

  test(
    'the four rolling ranges use the dashboard series and latest packet',
    () async {
      final snapshot = await repository.fetch();
      for (final period in Period.values) {
        final result = report(
          snapshot,
          rooms: {'room-2', 'room-3'},
          range: HistoryRange.rolling(period),
        );
        expect(result.times.first, now.subtract(period.duration));
        expect(result.times.last, now);
        expect(result.traces.map((t) => t.room.name), [
          'Open Office',
          'Lab 204',
        ]);
        for (final trace in result.traces) {
          expect(trace.values.last, trace.sensor!.liveValues.last);
          expect(
            trace.values,
            trace.sensor!.values.reversed
                .take(result.times.length)
                .toList()
                .reversed,
          );
        }
        expect(result.slots, result.times.length * 2);
      }
    },
  );

  test('calendar days include midnight, exclude next day and stay stable across polling', () async {
    final first = DateTime(2026, 12, 10);
    final range = HistoryRange.calendar(first, DateTime(2026, 12, 11));
    final past = report(await repository.fetch(), range: range);
    expect(past.times.first, first);
    expect(past.times.last, DateTime(2026, 12, 11, 23, 58));
    expect(past.times, hasLength(1440));
    now = now.add(const Duration(seconds: 35));
    final next = await repository.fetch();
    expect(next.syncedAt, now);
    expect(
      next.timestamps[next.timestamps.length - 2],
      now.subtract(const Duration(seconds: 35)),
    );
    final updated = report(next, range: range);
    expect(updated.times, past.times);
    expect(updated.traces.first.values, past.traces.first.values);
    expect(updated.statistics!.avg, past.statistics!.avg);
  });

  test('previous period excludes the shared boundary and is omitted when history is short', () async {
    final snapshot = await repository.fetch();
    final result = report(snapshot);
    final sensor = result.traces.first.sensor!;
    final values = sensor.values.getRange(3600, 4320).nonNulls;
    expect(
      result.previousMeans['room-1'],
      closeTo(values.reduce((a, b) => a + b) / values.length, 1e-8),
    );
    expect(
      report(
        snapshot,
        range: const HistoryRange.rolling(Period.week),
      ).previousMeans,
      isEmpty,
    );
  });

  test('population statistics omit missing values and use shared threshold boundaries', () {
    final stats = MeasurementStats.calculate(Metric.temperature, [
      null,
      14,
      18,
      26,
      30,
    ])!;
    expect((stats.min, stats.avg, stats.max, stats.count), (14, 22, 30, 4));
    expect(stats.deviation, closeTo(math.sqrt(40), 1e-9));
    expect((stats.critical, stats.warnings, stats.healthyPercent), (2, 1, 25));
    expect(MeasurementStats.calculate(Metric.noise, [null, null]), isNull);
  });

  test('averages drill down to exactly their constituent raw samples without double counting', () async {
    final result = report(await repository.fetch(), rooms: {'room-1'});
    final raw = result.traces.single;
    expect(result.plot(Resolution.samples).single, same(raw));
    for (final resolution in Resolution.values.skip(1)) {
      final trace = result.plot(resolution).single;
      final seen = <DateTime>[];
      for (var i = 0; i < trace.times.length; i++) {
        final rows = result.bucketReadings(Reading(trace, i)).toList();
        seen.addAll(rows.map((r) => r.time));
        final values = rows.map((r) => r.value!).toList();
        expect(
          trace.values[i],
          closeTo(values.reduce((a, b) => a + b) / values.length, 1e-8),
        );
      }
      expect(seen, result.times);
    }
  });

  test('unsupported rooms are distinct from intermittent and entirely missing sensors', () async {
    final data = report(await repository.fetch(), metric: Metric.noise);
    expect(data.unsupported.single.name, 'Lounge');
    expect(data.traces, hasLength(5));
    expect(data.missing, greaterThan(0));
    expect(data.statistics!.count + data.missing, data.slots);
    repository.scenario = Scenario.sensors;
    now = now.add(const Duration(hours: 2));
    final gap = report(
      await repository.fetch(),
      rooms: {'room-5'},
      range: const HistoryRange.rolling(Period.hour),
    );
    expect(gap.statistics, isNull);
    expect(gap.plot(Resolution.halfHour).single.values, [null, null]);
    expect(gap.readings.every((r) => r.quality == Quality.missing), isTrue);
  });

  test('offline history matches the last successful snapshot', () async {
    final before = report(await repository.fetch(), metric: Metric.co2);
    repository.scenario = Scenario.backend;
    now = now.add(const Duration(minutes: 11));
    final offline = report(await repository.fetch(), metric: Metric.co2);
    expect(offline.snapshot.online, isFalse);
    expect(offline.times, before.times);
    expect(offline.statistics!.critical, before.statistics!.critical);
    expect(offline.traces.first.latest.condition, Condition.critical);
  });

  test('CSV preserves UTF-8, quotes, gaps, UTC, IDs, numeric values and threshold classifications', () async {
    final device = Device('RS-4', connected: false, lastSeen: now);
    final room = Room(
      id: 'r4',
      name: '=Lab, "Étage"',
      devices: [device],
      sensors: {
        Metric.temperature: SensorSeries(
          device: device,
          sensorId: 'T4',
          values: [27.5, null],
          lastReading: now,
        ),
      },
    );
    final result = report(
      Snapshot(
        rooms: [room],
        timestamps: [now.subtract(const Duration(minutes: 2)), now],
        piOnline: true,
        backendOnline: true,
      ),
    );
    final lines = historyCsv(result).toList();
    expect(lines, hasLength(3));
    expect(lines[1], startsWith(result.times.first.toUtc().toIso8601String()));
    expect(lines[1], contains("\"'=Lab, \"\"Étage\"\"\""));
    expect(
      lines[1],
      endsWith('"RS-4","T4",temperature,°C,27.5,warning,received\r\n'),
    );
    expect(lines[2], endsWith('temperature,°C,,unknown,missing\r\n'));
    final directory = await Directory.systemTemp.createTemp('roomsense-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/history.csv');
    await writeHistoryCsv(result, file);
    expect(await file.readAsString(), lines.join());
  });

  test(
    'filtered CSV exports full resolution and no unselected devices',
    () async {
      final result = report(
        await repository.fetch(),
        rooms: {'room-3'},
        metric: Metric.humidity,
      );
      result.plot(Resolution.hour);
      final rows = historyCsv(result).skip(1);
      expect(rows, hasLength(721));
      expect(
        rows.every(
          (line) =>
              line.contains('"room-3","Lab 204","RS-05","RH-05",humidity,%,'),
        ),
        isTrue,
      );
    },
  );
}
