import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/alerts.dart';

bool _valid(Metric m, double value) =>
    value.isFinite &&
    switch (m) {
      Metric.temperature => value >= -100 && value <= 150,
      Metric.humidity => value >= 0 && value <= 100,
      Metric.co2 => value >= 0 && value <= 1000000,
      Metric.noise => value >= 0 && value <= 200,
    };

List<Evidence> _evidence(List<DateTime> times, List<double?> values, int end) {
  final start = (end - 7).clamp(0, end);
  return [
    for (var i = start; i <= end && i < times.length && i < values.length; i++)
      (time: times[i], value: values[i]?.isFinite == true ? values[i] : null),
  ];
}

Finding _violation(
  Room room,
  Metric metric,
  SensorSeries sensor,
  DateTime since,
  List<DateTime> times,
  int index,
) {
  final value = sensor.values[index]!;
  final (lc, lw, hw, hc) = room.bands(metric, times[index]);
  final low = metric.twoSided && value < lw;
  final critical = low ? value < lc : value >= hc;
  return Finding(
    AlertType.threshold,
    since,
    roomId: room.id,
    roomName: room.name,
    deviceId: sensor.device.id,
    deviceName: sensor.device.name,
    sensor: sensor.sensorId,
    metric: metric,
    value: value,
    low: low,
    limit: low ? (critical ? lc : lw) : (critical ? hc : hw),
    severity: critical ? Severity.critical : Severity.warning,
    evidence: _evidence(times, sensor.values, index),
  );
}

/// Classify a whole acquisition together. An offline node explains all its
/// missing channels, and an unavailable server explains a stale snapshot.
Iterable<Finding> detect(Snapshot data, DateTime now) sync* {
  final times = data.timestamps;
  final at = times.lastOrNull ?? now;
  for (final room in <Room?>[...data.rooms, null]) {
    for (final d in room?.devices ?? data.unassigned) {
      final missing = !d.connected || now.difference(d.lastSeen) >= staleAfter;
      if (missing) {
        yield Finding(
          d.connected ? AlertType.communication : AlertType.offline,
          d.lastSeen,
          deviceId: d.id,
          deviceName: d.name,
          roomId: room?.id,
          roomName: room?.name,
        );
      }
    }
    if (room == null) continue;
    for (final metric in Metric.values) {
      for (final s in room.current(metric)) {
        final device = s.device;
        if (!device.connected ||
            now.difference(device.lastSeen) >= staleAfter) {
          continue;
        }
        final v = times.isEmpty || s.values.length != times.length
            ? null
            : s.values.lastOrNull;
        final type = s.failed
            ? AlertType.failed
            : s.lastReading != null &&
                  now.difference(s.lastReading!) >= staleAfter
            ? AlertType.stale
            : v == null || s.lastReading == null
            ? AlertType.missing
            : !_valid(metric, v)
            ? AlertType.invalid
            : null;
        if (type != null) {
          yield Finding(
            type,
            type == AlertType.invalid ? at : s.lastReading ?? at,
            roomId: room.id,
            roomName: room.name,
            deviceId: device.id,
            deviceName: device.name,
            sensor: s.sensorId,
            metric: metric,
            value: v?.isFinite == true ? v : null,
            evidence: times.isEmpty
                ? const []
                : _evidence(times, s.values, times.length - 1),
          );
          continue;
        }
        final severity = room.evaluate(metric, v!, at);
        if (severity == Condition.healthy) continue;
        final low = metric.twoSided && v < room.bands(metric, at).$2;
        DateTime? crossing(List<double?> values, List<DateTime> ticks) {
          if (values.length != ticks.length) return null;
          for (var i = values.length - 2; i >= 0; i--) {
            final previous = values[i];
            if (previous == null ||
                !_valid(metric, previous) ||
                room.evaluate(metric, previous, ticks[i]) ==
                    Condition.healthy ||
                (metric.twoSided &&
                        previous < room.bands(metric, ticks[i]).$2) !=
                    low) {
              return ticks[i + 1];
            }
          }
          return null;
        }

        final since =
            crossing(s.liveValues, data.liveTimestamps) ??
            crossing(s.values, times) ??
            times.first;
        yield _violation(room, metric, s, since, times, times.length - 1);
      }
    }
  }
}

/// One initial import of completed runs. Only observations after that point
/// drive lifecycle transitions. A gap does not prove a recovery.
Iterable<
  ({
    Finding finding,
    Finding latest,
    DateTime last,
    DateTime end,
    int count,
    List<({DateTime time, Severity severity})> changes,
  })
>
priorViolations(Snapshot data) sync* {
  final times = data.timestamps;
  for (final room in data.historyRooms) {
    for (final metric in Metric.values) {
      for (final s in room.channels(metric)) {
        int? start;
        final changes = <({DateTime time, Severity severity})>[];
        Severity? previous;
        var low = false;
        for (var i = 0; i < s.values.length && i < times.length; i++) {
          final v = s.values[i];
          if (v == null || !_valid(metric, v)) {
            start = null;
            continue;
          }
          final healthy =
              room.evaluate(metric, v, times[i]) == Condition.healthy;
          final below = metric.twoSided && v < room.bands(metric, times[i]).$2;
          if (start != null && (healthy || below != low)) {
            yield (
              finding: _violation(room, metric, s, times[start], times, start),
              latest: _violation(room, metric, s, times[start], times, i - 1),
              changes: List.of(changes),
              last: times[i - 1],
              end: times[i],
              count: i - start,
            );
            start = null;
          }
          if (healthy) continue;
          if (start == null) {
            start = i;
            changes.clear();
            previous = null;
            low = below;
          }
          final level = room.evaluate(metric, v, times[i]) == Condition.critical
              ? Severity.critical
              : Severity.warning;
          if (previous != null && level != previous) {
            changes.add((time: times[i], severity: level));
          }
          previous = level;
        }
      }
    }
  }
}
