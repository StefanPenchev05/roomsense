import 'dart:math' as math;

import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/health.dart';
import '../application/assessment.dart';

/// Synthetic aggregate counters for a trailing minute. Each simulated
/// submission carries one measurement. No endpoint or credentials are used.
class SimulatedHealth implements HealthSource {
  DateTime? _boot, _started, _last, _brokerStart;
  final _success = <Component, DateTime>{};
  Set<SystemFault> _previous = {};
  int _interruptions = 0, _reconnections = 0, _pending = 0;
  int? _stored;
  DateTime? _backup;

  Map<Indicator, double> _resources(DateTime t, Set<SystemFault> faults) {
    final minutes = t.millisecondsSinceEpoch / 60000;
    final load = math.sin(minutes / 8) * 6 + math.sin(minutes / 39) * 8;
    bool has(SystemFault f) => faults.contains(f);
    if (has(SystemFault.server)) return {};
    return {
      Indicator.cpu: has(SystemFault.cpu) ? 96 : 32 + load,
      Indicator.memory: has(SystemFault.memory) ? 94 : 56 + load * .37,
      Indicator.storage: has(SystemFault.storage)
          ? 97
          : 42 + math.sin(minutes / 480) * 1.3,
      Indicator.temperature: has(SystemFault.heat) ? 84 : 50 + load * .45,
      if (!has(SystemFault.backend))
        Indicator.response: has(SystemFault.latency) ? 2100 : 68 + load * 2,
      if (!has(SystemFault.tunnel)) Indicator.latency: 24 + load * .7,
      if (!has(SystemFault.database)) Indicator.query: 6 + load * .15,
    };
  }

  @override
  Iterable<HealthPoint> history(DateTime until, Snapshot snapshot) sync* {
    // Seed a nominal baseline only for technical metrics. Actual fleet health
    // comes exclusively from observed inventory snapshots.
    final channels = snapshot.inventory.fold<int>(
      0,
      (n, d) => n + d.metrics.length,
    );
    for (var i = 7 * 24 * 12; i > 0; i--) {
      final time = until.subtract(Duration(minutes: i * 5));
      final rate = (channels * 12 * (.98 + .02 * math.sin(i / 8)))
          .roundToDouble();
      yield HealthPoint(
        time,
        {
          for (final c in Component.values)
            if (c != Component.fleet) c: ServiceState.operational,
        },
        {
          ..._resources(time, {}),
          Indicator.incoming: rate,
          Indicator.accepted: rate,
          Indicator.published: rate,
          Indicator.persisted: rate,
        },
      );
    }
  }

  @override
  HealthReport observe(DateTime time, Snapshot snapshot, {required bool slow}) {
    final faults = {
      ...snapshot.issues,
      if (slow && snapshot.online) SystemFault.latency,
    };
    bool has(SystemFault f) => faults.contains(f);
    final server = !has(SystemFault.server),
        app = server && !has(SystemFault.backend);
    final gateway = app && !has(SystemFault.readiness);
    final db = server && !has(SystemFault.database),
        mqtt = server && !has(SystemFault.broker);
    final worker = gateway && !has(SystemFault.worker);
    final route = server && !has(SystemFault.tunnel);
    final restarted = snapshot.restartedAt;
    _boot ??= time.subtract(const Duration(days: 12, hours: 3));
    if (restarted != null && restarted.isAfter(_boot!)) {
      _boot = restarted;
      _started = null;
    }
    if (app && _previous.contains(SystemFault.backend)) _started = time;
    _started ??= _boot!.add(const Duration(seconds: 14)).isAfter(time)
        ? _boot
        : _boot!.add(const Duration(seconds: 14));
    if (has(SystemFault.tunnel) && !_previous.contains(SystemFault.tunnel)) {
      _interruptions++;
    }
    if (mqtt && _previous.contains(SystemFault.broker)) {
      _reconnections++;
      _brokerStart = time;
    }
    if (_brokerStart == null || _brokerStart!.isBefore(_boot!)) {
      _brokerStart = _boot;
    }
    if (db && (_backup == null || time.difference(_backup!).inDays > 0)) {
      _backup = time.subtract(const Duration(hours: 4));
    }
    final fleet = inspectFleet(snapshot, time, unknown: !snapshot.online);
    final states = serviceStates(faults, fleet);
    final channels = snapshot.inventory
        .where(
          (d) =>
              d.active &&
              d.connected &&
              (!snapshot.online || time.difference(d.lastSeen) < staleAfter),
        )
        .fold<int>(0, (n, d) => n + d.metrics.length);
    final input = server
        ? math.max(
                0,
                channels - fleet.failed - fleet.outdated - fleet.missing,
              ) *
              12
        : 0;
    final rejected = gateway && input > 10 ? 2 : 0;
    final accepted = gateway ? input - rejected : 0;
    final published = mqtt ? accepted : 0;
    final consumed = worker ? published : 0;
    final persisted = db ? consumed : 0;
    final backlog = published - persisted;
    final seconds = (_last == null ? 0 : time.difference(_last!).inSeconds)
        .clamp(0, 60);
    _pending = backlog == 0
        ? 0
        : (_pending + math.max(1, (backlog * seconds / 60).round()));
    _stored ??= snapshot.historyRooms.fold<int>(
      0,
      (n, r) =>
          n +
          Metric.values.fold<int>(
            0,
            (s, m) =>
                s +
                r
                    .channels(m)
                    .fold<int>(
                      0,
                      (v, a) => v + a.values.whereType<double>().length,
                    ),
          ),
    );
    _stored = _stored! + (persisted * seconds / 60).round();
    _last = time;
    _previous = faults;
    final values = _resources(time, faults);
    final errors = !app
        ? 0
        : !gateway
        ? 180
        : !db || !mqtt
        ? 39
        : has(SystemFault.latency)
        ? 12
        : 1;
    final rates = (
      successful: app ? 180 - errors : 0,
      failed: errors,
      incoming: input,
      rejected: rejected,
      accepted: accepted,
      published: published,
      consumed: consumed,
      persisted: persisted,
      invalid: rejected == 0 ? 0 : 1,
      duplicates: rejected == 0 ? 0 : 1,
      processingErrors: consumed - persisted,
      delay:
          (values[Indicator.query] ?? 0) +
          18 +
          (has(SystemFault.cpu) ? 330 : 0),
    );
    if (server) {
      values.addAll({
        Indicator.incoming: input.toDouble(),
        Indicator.accepted: accepted.toDouble(),
        Indicator.published: published.toDouble(),
        Indicator.persisted: persisted.toDouble(),
      });
    }
    void success(Component c, bool ok) {
      if (ok) _success[c] = time;
    }

    success(Component.server, server);
    success(Component.backend, app);
    success(Component.api, app && rates.successful > 0);
    success(Component.database, db);
    success(Component.gateway, accepted > 0);
    success(Component.broker, published > 0);
    success(Component.worker, persisted > 0);
    success(Component.tunnel, route && gateway && db && mqtt);
    return HealthReport(
      point: HealthPoint(time, states, values),
      fleet: fleet,
      boot: _boot!,
      brokerStart: _brokerStart!,
      applicationStart: _started!,
      faults: faults,
      rates: rates,
      lastSuccess: Map.unmodifiable(_success),
      backup: _backup,
      backlog: _pending,
      interruptions: _interruptions,
      reconnections: _reconnections,
      stored: _stored!,
    );
  }
}
