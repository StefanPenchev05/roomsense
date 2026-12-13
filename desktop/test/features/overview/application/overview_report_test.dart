import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/overview/domain/environment.dart';
import 'package:roomsense/features/overview/infrastructure/simulated_overview_repository.dart';

void main() {
  late DateTime now;
  late SimulatedOverviewRepository repository;
  setUp(() {
    now = DateTime(2026, 12, 13, 14);
    repository = SimulatedOverviewRepository(clock: () => now);
  });

  Future<OverviewReport> read(Scenario scenario) async {
    repository.scenario = scenario;
    return OverviewReport(await repository.fetch(), now);
  }

  test(
    'summary, severity and acknowledgement come from the same devices',
    () async {
      final report = await read(Scenario.live);
      expect(report.rooms, hasLength(6));
      expect(report.devices, hasLength(12));
      expect(report.connected, 11);
      expect(report.count(Condition.healthy), 3);
      expect(report.count(Condition.warning), 2);
      expect(report.count(Condition.critical), 1);
      expect(report.alerts, hasLength(3));
      final critical = report.alerts.singleWhere(
        (a) => a.severity == Condition.critical,
      );
      expect(critical.room, report.rooms.first);
      expect(critical.device.id, 'RS-01');
      expect(critical.acknowledged, isFalse);
      expect(critical.description, 'High CO₂');
      expect(
        report.alerts.singleWhere((a) => a.acknowledged).room.name,
        'Lab 204',
      );
      expect(report.alerts.first.device.connected, isFalse);
      for (final room in report.rooms) {
        final problems = report.alertsFor(room);
        expect(problems.isEmpty, report.status(room) == Condition.healthy);
        for (final problem in problems) {
          expect(room.devices, contains(problem.device));
          expect(problem.since.isAfter(now), isFalse);
        }
      }
    },
  );

  test(
    'a reconnect clears the technical alert and keeps the gap in history',
    () async {
      final before = await read(Scenario.live);
      final studio = before.rooms[3];
      expect(studio.connected, 1);
      expect(studio.availability(Metric.noise, now), Availability.unavailable);
      now = now.add(const Duration(minutes: 4));
      final after = await read(Scenario.live);
      expect(after.connected, 12);
      final room = after.rooms[3];
      expect(after.alertsFor(room), isEmpty);
      final trend = after.trend(Metric.noise, Period.hour, room: room);
      expect(trend.current, isNotNull);
      expect(trend.points[trend.points.length - 3].value, isNull);
    },
  );

  test(
    'stale, unavailable and unsupported sensors are distinct and excluded',
    () async {
      now = now.add(const Duration(minutes: 6));
      final report = await read(Scenario.sensors);
      expect(
        report.rooms.first.availability(Metric.co2, now),
        Availability.unavailable,
      );
      expect(
        report.rooms[2].availability(Metric.humidity, now),
        Availability.outdated,
      );
      expect(
        report.rooms.last.availability(Metric.noise, now),
        Availability.unsupported,
      );
      expect(report.rooms[1].devices.last.lastSeen.isBefore(now), isTrue);
      final co2 = report.trend(Metric.co2, Period.hour);
      final valid = report.rooms
          .skip(1)
          .map((r) => r.sensors[Metric.co2]!.values.last!);
      expect(co2.contributors, 5);
      expect(co2.current, valid.reduce((a, b) => a + b) / 5);
      expect(report.trend(Metric.noise, Period.day).contributors, 4);
      final stale = report.trend(
        Metric.humidity,
        Period.hour,
        room: report.rooms[2],
      );
      expect(stale.current, isNull);
      expect(stale.hasData, isTrue);
      expect(stale.delta, isNull);
      expect(
        report
            .trend(Metric.noise, Period.week, room: report.rooms.last)
            .hasData,
        isFalse,
      );
    },
  );

  test(
    'period statistics use the selected room and identify a real change',
    () async {
      final report = await read(Scenario.live);
      final room = report.rooms.first;
      for (final period in Period.values) {
        final trend = report.trend(Metric.co2, period, room: room);
        expect(
          trend.points.last.time.difference(trend.points.first.time),
          period.duration,
        );
        final raw =
            room.sensors[Metric.co2]!.values.reversed
                .take(period.duration.inMinutes ~/ 2 + 1)
                .whereType<double>()
                .toList()
              ..sort();
        expect(trend.maximum, raw.last);
        expect(trend.minimum, raw.first);
        expect(
          trend.average,
          closeTo(raw.reduce((a, b) => a + b) / raw.length, .0001),
        );
        expect(trend.change!.delta, greaterThan(200));
      }
    },
  );

  test('gaps cannot trigger a significant change or count as zero', () {
    final trend = Trend(
      Metric.temperature,
      Period.hour,
      [
        (time: now, value: 20.0),
        (time: now.add(const Duration(minutes: 15)), value: null),
        (time: now.add(const Duration(minutes: 30)), value: 25.0),
      ],
      Availability.current,
      1,
    );
    expect(trend.change, isNull);
    expect(trend.average, 22.5);
  });

  test(
    'lost connections preserve the last sync and do not invent new alerts',
    () async {
      final report = await read(Scenario.live);
      now = now.add(staleAfter);
      for (final mode in [Scenario.offline, Scenario.backend]) {
        final offline = await read(mode);
        expect(offline.snapshot.piOnline, mode == Scenario.backend);
        expect(offline.snapshot.backendOnline, isFalse);
        expect(offline.snapshot.syncedAt, report.snapshot.syncedAt);
        expect(offline.outdated, isTrue);
        expect(offline.count(Condition.unknown), report.rooms.length);
        expect(
          offline.trend(Metric.temperature, Period.hour).availability,
          Availability.outdated,
        );
        expect(
          offline.alerts.map((a) => a.description),
          report.alerts.map((a) => a.description),
        );
      }
      final fresh = await read(Scenario.normal);
      expect(fresh.outdated, isFalse);
      expect(fresh.connected, fresh.devices.length);
      expect(fresh.count(Condition.healthy), fresh.rooms.length);
      expect(fresh.alerts, isEmpty);
    },
  );

  test(
    'empty registries have no zero-valued measurements or healthy rooms',
    () async {
      for (final scenario in [Scenario.empty, Scenario.noDevices]) {
        final report = await read(scenario);
        expect(report.rooms, hasLength(scenario == Scenario.empty ? 0 : 6));
        expect(report.count(Condition.healthy), 0);
        expect(report.connected, 0);
        expect(report.alerts, isEmpty);
        expect(report.trend(Metric.humidity, Period.hour).hasData, isFalse);
      }
    },
  );
}
