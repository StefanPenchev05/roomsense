import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/health.dart';

/// Session history belongs to the shared acquisition lifecycle. Changing tabs
/// or opening diagnostics never generates telemetry or advances counters.
class HealthLog {
  HealthLog(this.source);
  final HealthSource? source;
  HealthReport? report;
  HealthPoint? lastResources;
  DateTime? lastCheck;
  final history = <HealthPoint>[];
  final events = <HealthEvent>[];
  final diagnostics = <Diagnostics>[];
  HealthPoint? current;
  bool get stale => current != null && current != report?.point;
  void observe(
    Snapshot? data,
    DateTime now, {
    bool failed = false,
    bool slow = false,
  }) {
    final previous = report;
    final lost = stale;
    final origin = source;
    void event(Component c, EventLevel level, String text, {String? device}) {
      events.add(HealthEvent(now, c, level, text, device: device));
    }

    if (data == null ||
        failed ||
        origin == null ||
        (data.online &&
            data.timestamps.isNotEmpty &&
            now.difference(data.syncedAt) >= staleAfter)) {
      if (!lost) {
        event(
          Component.api,
          EventLevel.warning,
          origin == null ? 'Health data unavailable' : 'Data sync failed',
        );
      }
      current = HealthPoint(now, {}, {});
    } else {
      final next = origin.observe(now, data, slow: slow);
      final point = next.point;
      if (point[Indicator.cpu] != null) lastResources = point;
      if (!next.faults.contains(SystemFault.server) &&
          !next.faults.contains(SystemFault.tunnel)) {
        lastCheck = now;
      }
      if (previous == null) {
        history.insertAll(
          0,
          origin
              .history(now, data)
              .where(
                (p) => history.isEmpty || p.time.isBefore(history.first.time),
              ),
        );
        events.insert(
          0,
          HealthEvent(
            next.boot,
            Component.server,
            EventLevel.info,
            'Server started',
          ),
        );
      } else if (previous.boot != next.boot) {
        event(Component.server, EventLevel.info, 'Server restarted');
      }
      if (lost) event(Component.api, EventLevel.info, 'Health checks resumed');
      for (final f in next.faults.difference(previous?.faults ?? {})) {
        event(
          f.component,
          f.interruptsSync ? EventLevel.critical : EventLevel.warning,
          f.label,
        );
        if (f.interruptsSync) {
          event(
            Component.api,
            EventLevel.warning,
            'Measurement sync interrupted',
          );
        }
      }
      if (previous != null) {
        for (final component
            in previous.faults
                .difference(next.faults)
                .map((f) => f.component)
                .toSet()) {
          if (point.state(component) == ServiceState.operational) {
            event(component, EventLevel.info, 'Service restored');
          }
        }
        if (previous.ready != next.ready &&
            !next.faults.contains(SystemFault.readiness)) {
          event(
            Component.backend,
            next.ready ? EventLevel.info : EventLevel.warning,
            next.ready ? 'Ready for requests' : 'Backend not ready',
          );
        }
      }
      for (final d in next.fleet.devices) {
        if (d.link == LinkState.unknown) continue;
        final before = previous?.fleet.devices
            .where((a) => a.device.id == d.device.id)
            .firstOrNull;
        String? issue(DeviceCheck? x) {
          if (x == null) return null;
          if (x.link == LinkState.offline) return 'Device offline';
          if (x.link == LinkState.silent) return 'Device not responding';
          if (x.failed > 0) return 'Sensor failure';
          if (x.outdated > 0) return 'Outdated measurement';
          if (x.missing > 0) return 'Missing measurement';
          return null;
        }

        final message = issue(d);
        if (message != issue(before)) {
          event(
            Component.fleet,
            message == null ? EventLevel.info : EventLevel.warning,
            message ?? 'Device communication restored',
            device: d.device.id,
          );
        }
      }
      report = next;
      current = point;
    }
    history.add(current!);
    history.removeWhere((s) => now.difference(s.time) > Period.week.duration);
    if (events.length > 500) events.removeRange(0, events.length - 500);
  }

  Diagnostics check(DateTime time) {
    final run = Diagnostics(time, current ?? HealthPoint(time, {}, {}));
    diagnostics.insert(0, run);
    if (diagnostics.length > 25) diagnostics.removeLast();
    return run;
  }
}
