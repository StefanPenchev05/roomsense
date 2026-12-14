import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/health.dart';

Fleet inspectFleet(Snapshot snapshot, DateTime now, {bool unknown = false}) {
  final devices = <DeviceCheck>[];
  for (final d in snapshot.inventory) {
    final link = !d.active
        ? LinkState.inactive
        : unknown
        ? LinkState.unknown
        : !d.connected
        ? LinkState.offline
        : now.difference(d.lastSeen) >= staleAfter
        ? LinkState.silent
        : LinkState.online;
    var failed = 0, outdated = 0, missing = 0;
    DateTime? last;
    for (final room in snapshot.rooms) {
      for (final m in Metric.values) {
        for (final sensor
            in room.current(m).where((s) => s.device.id == d.id)) {
          final t = sensor.lastReading;
          if (t != null && (last == null || t.isAfter(last))) last = t;
          if (link == LinkState.online || link == LinkState.silent) {
            switch (sensor.availability(now)) {
              case Availability.failed:
                failed++;
              case Availability.outdated:
                outdated++;
              case Availability.unavailable:
                missing++;
              default:
                break;
            }
          }
        }
      }
    }
    devices.add((
      device: d,
      link: link,
      failed: failed,
      outdated: outdated,
      missing: missing,
      lastSubmission: last,
    ));
  }
  return Fleet(devices);
}

Map<Component, ServiceState> serviceStates(
  Set<SystemFault> faults,
  Fleet fleet,
) {
  const ok = ServiceState.operational,
      down = ServiceState.unavailable,
      warn = ServiceState.degraded;
  bool has(SystemFault f) => faults.contains(f);
  if (has(SystemFault.server)) {
    return {Component.server: down, Component.fleet: ServiceState.unknown};
  }
  final stopped = has(SystemFault.backend);
  final db = has(SystemFault.database), mqtt = has(SystemFault.broker);
  final starting = has(SystemFault.readiness);
  final blocked = stopped || starting;
  final pressure = faults.any((f) => f.component == Component.server);
  return {
    Component.server: pressure ? warn : ok,
    Component.backend: stopped
        ? down
        : starting || db || mqtt
        ? warn
        : ok,
    Component.api: blocked
        ? down
        : db || mqtt || has(SystemFault.latency)
        ? warn
        : ok,
    Component.gateway: blocked
        ? down
        : mqtt
        ? warn
        : ok,
    Component.database: db
        ? down
        : has(SystemFault.storage)
        ? warn
        : ok,
    Component.broker: mqtt ? down : ok,
    Component.worker: stopped || has(SystemFault.worker)
        ? down
        : db || mqtt || starting
        ? warn
        : ok,
    Component.tunnel: has(SystemFault.tunnel) ? down : ok,
    Component.fleet: fleet.state,
  };
}

class PerformanceWindow {
  PerformanceWindow(Iterable<HealthPoint> history, this.period, DateTime end)
    : samples = history
          .where(
            (s) =>
                !s.time.isBefore(end.subtract(period.duration)) &&
                !s.time.isAfter(end),
          )
          .toList();
  final Period period;
  final List<HealthPoint> samples;

  /// Unknown observations are not evidence of availability or downtime.
  double? availability(Component c) {
    final known = samples.where((s) => s.state(c) != ServiceState.unknown);
    if (known.isEmpty) return null;
    return 100 *
        known.where((s) => s.state(c) != ServiceState.unavailable).length /
        known.length;
  }

  ({double min, double max, double mean, double delta, DateTime peak})? stats(
    Indicator i,
  ) {
    var min = double.infinity,
        max = double.negativeInfinity,
        sum = 0.0,
        delta = 0.0,
        count = 0;
    double? last;
    late DateTime peak;
    for (final point in samples) {
      final v = point[i];
      if (v == null) {
        last = null;
        continue;
      }
      if (v < min) min = v;
      if (v > max) {
        max = v;
        peak = point.time;
      }
      if (last != null && (v - last).abs() > delta.abs()) delta = v - last;
      last = v;
      sum += v;
      count++;
    }
    return count == 0
        ? null
        : (min: min, max: max, mean: sum / count, delta: delta, peak: peak);
  }
}

List<HealthEvent> selectEvents(
  Iterable<HealthEvent> events, {
  required String Function(String) tr,
  String query = '',
  Component? component,
  EventLevel? severity,
  bool newest = true,
}) {
  final text = query.trim().toLowerCase();
  final rows = events.where(
    (e) =>
        (component == null || e.component == component) &&
        (severity == null || e.level == severity) &&
        [
          tr(e.message),
          tr(e.level.label),
          tr(e.component.label),
          ?e.device,
        ].join(' ').toLowerCase().contains(text),
  );
  return newest ? rows.toList().reversed.toList() : rows.toList();
}
