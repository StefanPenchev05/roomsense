import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/alerts/application/alert_engine.dart';
import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:roomsense/features/alerts/infrastructure/alert_store.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/system_health/application/assessment.dart';
import 'package:roomsense/features/system_health/application/health_log.dart';
import 'package:roomsense/features/system_health/domain/health.dart';
import 'package:roomsense/features/system_health/infrastructure/simulated_health.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

void main() {
  late DateTime time;
  late SimulatedTelemetryRepository sim;
  late HealthLog log;
  late AlertEngine alerts;
  setUp(() {
    time = DateTime(2026, 1, 1, 12);
    sim = SimulatedTelemetryRepository(clock: () => time);
    log = HealthLog(SimulatedHealth());
    alerts = AlertEngine(AlertBook());
  });
  Future<HealthReport> sample(
    Scenario mode, {
    Preferences prefs = const Preferences(),
  }) async {
    sim.scenario = mode;
    time = time.add(const Duration(seconds: 30));
    final data = await sim.fetch();
    log.observe(data, time);
    alerts.observe(data, time, user: 'alex', preferences: prefs);
    return log.report!;
  }

  test(
    'healthy inventory, technical baseline and dependency availability agree',
    () async {
      final r = await sample(Scenario.normal);
      expect(r.point.overall, ServiceState.operational);
      expect(r.point.count(ServiceState.operational), Component.values.length);
      expect(r.fleet.reliability, 100);
      expect(r.fleet.devices, hasLength(12));
      expect(r.live && r.ready && r.remote, isTrue);
      expect(r.rates.accepted, r.rates.incoming - r.rates.rejected);
      expect(r.rates.persisted, r.rates.accepted);
      expect(r.lastSuccess[Component.worker], time);
      expect(log.history.length, greaterThan(2000));
    },
  );

  test('running without readiness differs from a stopped process or unreachable host', () async {
    final starting = await sample(Scenario.notReady);
    expect(starting.live, isTrue);
    expect(starting.ready, isFalse);
    expect(starting.point.state(Component.api), ServiceState.unavailable);
    expect(starting.point.state(Component.database), ServiceState.operational);
    expect(starting.rates.accepted, 0);
    final stopped = await sample(Scenario.backend);
    expect(stopped.live, isFalse);
    expect(stopped.point.state(Component.server), ServiceState.operational);
    final down = await sample(Scenario.offline);
    expect(down.point.state(Component.server), ServiceState.unavailable);
    expect(down.point.state(Component.database), ServiceState.unknown);
    expect(down.point[Indicator.cpu], isNull);
    expect(down.fleet.count(LinkState.unknown), 12);
    final restarted = await sample(Scenario.recovery);
    expect(restarted.boot.isAfter(starting.boot), isTrue);
    expect(log.events.any((e) => e.message == 'Server restarted'), isTrue);
    expect(alerts.book.active, isEmpty);
  });

  test(
    'Settings checks follow remote readiness even when local writes stop',
    () async {
      for (final mode in Scenario.values) {
        if (mode == Scenario.failure || mode == Scenario.slow) continue;
        final r = await sample(mode);
        final error = await sim.testConnection('https://room.example/api', 5);
        expect(error == null, r.remote, reason: mode.label);
        if (!r.remote) {
          expect(error, mode.faults.single.label);
        }
      }
    },
  );

  test('a broken tunnel leaves local API and writes available and preserves remote timestamps', () async {
    final before = await sample(Scenario.normal);
    final r = await sample(Scenario.tunnel);
    expect(r.point.state(Component.tunnel), ServiceState.unavailable);
    expect(r.ready, isTrue);
    expect(r.remote, isFalse);
    expect(r.rates.persisted, greaterThan(0));
    expect(r.lastSuccess[Component.worker], time);
    expect(r.lastSuccess[Component.tunnel], before.point.time);
    expect((await sample(Scenario.tunnel)).interruptions, 1);
    final snapshot = await sim.fetch();
    expect(snapshot.online, isFalse);
    expect(snapshot.syncedAt, before.point.time);
    expect(snapshot.piOnline && snapshot.backendOnline, isTrue);
  });

  test(
    'acceptance, publication, consumption and persistence fail independently',
    () async {
      final before = await sample(Scenario.normal);
      final db = await sample(Scenario.database);
      expect(db.rates.published, greaterThan(0));
      expect(db.rates.consumed, db.rates.published);
      expect(db.rates.persisted, 0);
      expect(db.rates.processingErrors, greaterThan(0));
      expect(db.stored, before.stored);
      expect(db.lastSuccess[Component.worker], before.point.time);
      expect(db.backup, before.backup);
      final worker = await sample(Scenario.worker);
      expect(worker.rates.published, greaterThan(0));
      expect(worker.rates.consumed, 0);
      expect(worker.backlog, greaterThan(0));
      expect(worker.ready, isTrue);
      final broker = await sample(Scenario.broker);
      expect(broker.rates.accepted, greaterThan(0));
      expect(broker.rates.published, 0);
      expect(broker.rates.persisted, 0);
      final recovery = await sample(Scenario.recovery);
      expect(recovery.reconnections, 1);
      expect(recovery.rates.persisted, greaterThan(0));
      expect(recovery.point.overall, ServiceState.operational);
    },
  );

  test(
    'recovered telemetry retains unsaved intervals but tunnel gaps backfill',
    () async {
      await sample(Scenario.normal);
      final start = time;
      sim.scenario = Scenario.database;
      time = time.add(const Duration(minutes: 4));
      await sim.fetch();
      sim.scenario = Scenario.recovery;
      final recovered = time;
      time = time.add(const Duration(minutes: 2));
      sim.scenario = Scenario.tunnel;
      final remote = time;
      time = time.add(const Duration(minutes: 4));
      sim.scenario = Scenario.recovery;
      final data = await sim.fetch();
      final s = data.rooms.first.sensors[Metric.temperature]!;
      for (final (i, t) in data.timestamps.indexed) {
        if (t.isAfter(start) && t.isBefore(recovered)) {
          expect(s.values[i], isNull);
        }
        if (t.isAfter(remote)) expect(s.values[i], isNotNull);
      }
      expect(s.liveValues.last, isNotNull);
      expect(s.liveValues, contains(null));
    },
  );

  test(
    'resource pressure reaches the correct threshold and recovers',
    () async {
      for (final (mode, indicator) in [
        (Scenario.cpu, Indicator.cpu),
        (Scenario.memory, Indicator.memory),
        (Scenario.storage, Indicator.storage),
        (Scenario.heat, Indicator.temperature),
        (Scenario.latency, Indicator.response),
      ]) {
        final r = await sample(mode);
        expect(r.point[indicator], greaterThanOrEqualTo(indicator.warning!));
        expect(r.point.state(indicator.component), ServiceState.degraded);
        expect(r.rates.persisted, greaterThan(0));
        expect(r.live, isTrue);
      }
      final partial = await sample(Scenario.partial);
      expect(
        partial.point.count(ServiceState.degraded),
        greaterThanOrEqualTo(2),
      );
      expect(
        alerts.book.active.where(
          (r) => r.origin.type.category == AlertCategory.infrastructure,
        ),
        hasLength(3),
      );
      final recovery = await sample(Scenario.recovery);
      expect(recovery.point.overall, ServiceState.operational);
      expect(
        alerts.book.active.where(
          (r) => r.origin.type.category == AlertCategory.infrastructure,
        ),
        isEmpty,
      );
    },
  );

  test('one service outage produces a single incident and respects notification suppression', () async {
    final prefs = const Preferences().withValue(Pref.health, false);
    await sample(Scenario.normal);
    await sample(Scenario.database, prefs: prefs);
    await sample(Scenario.database, prefs: prefs);
    final incident = alerts.book.active.single;
    expect(incident.origin.type, AlertType.database);
    expect(incident.severity, Severity.critical);
    expect(incident.observations, 2);
    expect(alerts.book.inbox('alex'), isEmpty);
    expect(
      log.events.where((e) => e.component == Component.database),
      hasLength(1),
    );
    await sample(Scenario.normal);
    expect(incident.reason, ResolutionReason.recovered);
    await sample(Scenario.database);
    expect(alerts.book.active.single.occurrence, 2);
    expect(alerts.book.inbox('alex'), hasLength(1));
  });

  test('fleet uses the shared device identities, stale channels and connectivity status', () async {
    final r = await sample(Scenario.sensors);
    expect(r.fleet.count(LinkState.offline), 1);
    expect(r.fleet.outdated, 1);
    expect(r.fleet.missing, 1);
    expect(r.fleet.failed, 1);
    expect(r.fleet.reliability, closeTo(100 * 11 / 12, .01));
    final fault = await sample(Scenario.communication);
    expect(fault.fleet.count(LinkState.silent), 1);
    expect(fault.fleet.devices.first.device.id, 'RS-01');
    expect(
      alerts.book.active.any((r) => r.origin.type == AlertType.communication),
      isTrue,
    );
    final empty = await sample(Scenario.noDevices);
    expect(empty.fleet.state, ServiceState.unknown);
    expect(empty.fleet.reliability, isNull);
    expect(empty.rates.incoming, 0);
  });

  test('failed checks keep the last values and diagnostics are read-only snapshots', () async {
    final r = await sample(Scenario.normal);
    log.observe(null, time.add(const Duration(seconds: 1)), failed: true);
    expect(log.stale, isTrue);
    expect(log.report, same(r));
    expect(log.current!.overall, ServiceState.unknown);
    final size = log.history.length;
    final failed = log.check(time);
    expect(failed.passed, isFalse);
    expect(log.history.length, size);
    await sample(Scenario.normal);
    expect(log.check(time).passed, isTrue);
    expect(log.diagnostics.last, same(failed));
    expect(failed.passed, isFalse);
    expect(log.stale, isFalse);
  });

  test('period statistics exclude gaps and unknown observations without counting them as downtime', () {
    HealthPoint point(int minutes, ServiceState status, double? v) =>
        HealthPoint(
          time.subtract(Duration(minutes: minutes)),
          {Component.api: status},
          {Indicator.response: ?v},
        );
    final slice = PerformanceWindow(
      [
        point(61, ServiceState.operational, 900),
        point(60, ServiceState.operational, 40),
        point(30, ServiceState.degraded, 100),
        point(12, ServiceState.unknown, null),
        point(9, ServiceState.unavailable, null),
        point(0, ServiceState.operational, 30),
      ],
      Period.hour,
      time,
    );
    expect(slice.samples.length, 5);
    expect(slice.availability(Component.api), 75);
    expect(slice.availability(Component.fleet), isNull);
    final s = slice.stats(Indicator.response)!;
    expect(s.max, 100);
    expect(s.min, 30);
    expect(s.mean, closeTo(170 / 3, .01));
    expect(s.delta, 60);
    expect(slice.stats(Indicator.cpu), isNull);
  });

  test('events can be searched and filtered by translated description, component and severity', () async {
    await sample(Scenario.normal);
    await sample(Scenario.broker);
    await sample(Scenario.recovery);
    String translate(String key) =>
        key == SystemFault.broker.label ? 'Courtier indisponible' : key;
    expect(
      selectEvents(
        log.events,
        tr: translate,
        query: 'COURTIER',
        component: Component.broker,
        severity: EventLevel.critical,
      ).single.message,
      SystemFault.broker.label,
    );
    expect(
      selectEvents(log.events, tr: translate, newest: false).first.message,
      'Server started',
    );
    expect(
      selectEvents(log.events, tr: translate, query: 'admin-token'),
      isEmpty,
    );
  });

  test('a v1 archive upgrades with its existing alerts, preferences and read receipts intact', () async {
    await sample(Scenario.live);
    alerts.book.rules[0] = alerts.book.rules[0].toggle(false);
    alerts.book.notices.first.read = true;
    final data = jsonDecode(encodeAlerts(alerts.book)) as Map;
    data['version'] = 1;
    (data['rules'] as List).removeWhere(
      (j) =>
          AlertType.values.byName(j['type']).index > AlertType.degraded.index,
    );
    final restored = decodeAlerts(jsonEncode(data));
    expect(restored.records.length, alerts.book.records.length);
    expect(restored.notices.first.read, isTrue);
    expect(restored.rules.first.enabled, isFalse);
    expect(
      restored.rules.map((r) => r.key).toSet().length,
      AlertRule.defaults().length,
    );
    expect(restored.rules.any((r) => r.type == AlertType.database), isTrue);
  });
}
