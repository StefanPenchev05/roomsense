import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/monitoring/application/monitoring_report.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

void main() {
  late SimulatedTelemetryRepository repository;
  late DateTime now;
  setUp(() {
    now = DateTime(2026, 12, 13, 14);
    repository = SimulatedTelemetryRepository(clock: () => now);
  });
  Future<MonitoringReport> read({
    Scenario mode = Scenario.live,
    Window window = Window.fifteen,
    Set<String> rooms = const {},
    String? device,
    String? sensor,
    Set<Metric> metrics = const {},
  }) async {
    repository.scenario = mode;
    return MonitoringReport(
      snapshot: await repository.fetch(),
      now: now,
      window: window,
      roomIds: rooms,
      deviceId: device,
      sensorId: sensor,
      metrics: metrics,
    );
  }

  test('latest values, thresholds and incidents agree with Overview', () async {
    final report = await read();
    final overview = OverviewReport(report.snapshot, now);
    expect(report.groups, hasLength(4));
    for (final traces in report.groups.values) {
      expect(traces, hasLength(6));
      for (final trace in traces) {
        final channel = trace.room.sensors[trace.metric];
        expect(trace.latest.value, channel?.values.last);
        expect(trace.latest.time, overview.snapshot.syncedAt);
        if (trace.latest.value == null) continue;
        final status = trace.metric.evaluate(trace.latest.value!);
        expect(trace.latest.condition, status);
        if (status != Condition.healthy) {
          expect(overview.alertsFor(trace.room).single.device, channel!.device);
          expect(overview.status(trace.room), status);
        }
      }
    }
    expect(
      report.groups[Metric.co2]!.first.statistics!.violations,
      greaterThan(0),
    );
    expect(
      report.groups[Metric.humidity]![2].latest.condition,
      Condition.warning,
    );
    expect(report.groups[Metric.noise]![3].quality, Quality.offline);
    expect(report.groups[Metric.noise]!.last.quality, Quality.unsupported);
  });

  test(
    'selection intersects rooms, compatible devices and sensor capabilities',
    () async {
      final comparison = await read(
        rooms: {'room-1', 'room-3'},
        metrics: {Metric.co2, Metric.humidity},
      );
      expect(
        comparison.groups.keys,
        unorderedEquals([Metric.co2, Metric.humidity]),
      );
      expect(comparison.devices, hasLength(4));
      expect(comparison.groups[Metric.co2]!.map((t) => t.room.name), [
        'Conference A',
        'Lab 204',
      ]);
      expect((await read(device: 'RS-02')).groups.keys, [Metric.noise]);
      expect((await read(device: 'RS-12')).groups, isEmpty);
      final channel = await read(sensor: 'RH-05');
      expect(channel.groups.keys, [Metric.humidity]);
      expect(channel.recent.every((r) => r.trace.sensorId == 'RH-05'), isTrue);
      expect(channel.recent.first.trace.sensor!.device.id, 'RS-05');
    },
  );

  test('window statistics use available observations only and retain the actual timestamps', () async {
    for (final window in Window.values) {
      final report = await read(window: window);
      final trace = report.groups[Metric.noise]![3];
      expect(trace.times, hasLength(window.minutes * 12 + 1));
      expect(
        trace.times.last.difference(trace.times.first),
        Duration(minutes: window.minutes),
      );
      final values = trace.values.nonNulls.toList()..sort();
      expect(values.length, lessThan(trace.times.length));
      final stats = trace.statistics!;
      expect(stats.count, values.length);
      expect(stats.min, values.first);
      expect(stats.max, values.last);
      expect(
        stats.avg,
        closeTo(values.reduce((a, b) => a + b) / values.length, .0001),
      );
    }
  });

  test(
    'a failed sensor, a missing packet and stale data stay distinct',
    () async {
      final report = await read(mode: Scenario.sensors);
      final failed = report.groups[Metric.temperature]![4];
      expect(failed.quality, Quality.failed);
      expect(failed.latest.condition, Condition.unknown);
      expect(
        OverviewReport(
          report.snapshot,
          now,
        ).alertsFor(failed.room).single.device,
        failed.sensor!.device,
      );
      expect(report.groups[Metric.co2]!.first.quality, Quality.missing);
      final stale = report.groups[Metric.humidity]![2];
      expect(stale.quality, Quality.outdated);
      expect(stale.statistics, isNull);
      expect(stale.latest.value, isNull);
      expect(
        (await read(
          mode: Scenario.sensors,
          window: Window.thirty,
        )).groups[Metric.humidity]![2].statistics,
        isNotNull,
      );
    },
  );

  test(
    'cached data never appears live and reconnecting keeps real sensor gaps',
    () async {
      final first = await read();
      now = now.add(const Duration(seconds: 5));
      for (final mode in [Scenario.offline, Scenario.backend]) {
        final outage = await read(mode: mode);
        expect(outage.snapshot.syncedAt, first.snapshot.syncedAt);
        expect(outage.cached, isTrue);
        expect(
          outage.groups[Metric.temperature]!.first.quality,
          Quality.cached,
        );
      }
      now = now.add(const Duration(minutes: 4));
      final resumed = await read();
      final trace = resumed.groups[Metric.noise]![3];
      expect(trace.latest.quality, Quality.received);
      expect(
        trace.values[trace.times.indexOf(first.snapshot.syncedAt)],
        isNull,
      );
      expect(resumed.snapshot.syncedAt, now);
    },
  );
}
