import 'package:roomsense/features/telemetry/domain/environment.dart';

enum Window {
  five('5m', 5),
  fifteen('15m', 15),
  thirty('30m', 30),
  hour('1h', 60);

  const Window(this.label, this.minutes);
  final String label;
  final int minutes;
}

enum Quality {
  received('Received'),
  missing('Missing'),
  outdated('Outdated'),
  offline('Device offline'),
  failed('Sensor failure'),
  unsupported('Unsupported'),
  cached('Last known');

  const Quality(this.label);
  final String label;
}

class Reading {
  const Reading(this.trace, this.index);
  final Trace trace;
  final int index;
  DateTime get time => trace.times[index];
  bool get latest => index == trace.times.length - 1;
  double? get value => trace.values[index];
  Quality get quality => latest
      ? trace.quality
      : value == null
      ? Quality.missing
      : Quality.received;
  Condition get condition => value == null || quality != Quality.received
      ? Condition.unknown
      : trace.metric.evaluate(value!);
}

/// One room's observations for a single physical measurement channel.
class Trace {
  Trace({
    required this.metric,
    required this.room,
    required this.colorIndex,
    required this.sensor,
    required this.times,
    required this.values,
    required this.quality,
  });

  final Metric metric;
  final Room room;
  final int colorIndex;
  final SensorSeries? sensor;
  final List<DateTime> times;
  final List<double?> values;
  final Quality quality;
  String get sensorId => sensor?.sensorId ?? '—';
  Reading get latest => Reading(this, times.length - 1);
  late final statistics = _summarize();

  ({double min, double avg, double max, int count, int violations})?
  _summarize() {
    var min = double.infinity;
    var max = double.negativeInfinity;
    var sum = 0.0;
    var count = 0;
    var violations = 0;
    for (final value in values.nonNulls) {
      if (value < min) min = value;
      if (value > max) max = value;
      if (metric.evaluate(value) != Condition.healthy) violations++;
      sum += value;
      count++;
    }
    return count == 0
        ? null
        : (
            min: min,
            avg: sum / count,
            max: max,
            count: count,
            violations: violations,
          );
  }
}

/// Resolves all filters against one immutable acquisition. Charts and the
/// recent-reading list use the same timeline, gaps, sensor IDs and qualities.
class MonitoringReport {
  MonitoringReport({
    required this.snapshot,
    required DateTime now,
    required Window window,
    required Set<String> roomIds,
    required String? deviceId,
    required String? sensorId,
    required Set<Metric> metrics,
    bool failed = false,
  }) : cached =
           !snapshot.online ||
           failed ||
           now.difference(snapshot.syncedAt) >= staleAfter {
    final live = snapshot.liveTimestamps.isNotEmpty;
    final timeline = live ? snapshot.liveTimestamps : snapshot.timestamps;
    final start = snapshot.syncedAt.subtract(Duration(minutes: window.minutes));
    final offset = timeline.indexWhere((t) => !t.isBefore(start));
    times = timeline.sublist(offset);
    for (final (index, room) in snapshot.rooms.indexed) {
      if (roomIds.isNotEmpty && !roomIds.contains(room.id)) continue;
      devices.addAll(room.devices);
      if (deviceId != null && !room.devices.any((d) => d.id == deviceId)) {
        continue;
      }
      for (final metric in Metric.values) {
        final sensor = room.sensors[metric];
        if (deviceId != null && sensor?.device.id != deviceId) continue;
        if (sensor != null) {
          sensors.add((room: room, metric: metric, sensor: sensor));
        }
        if (sensorId != null && sensor?.sensorId != sensorId) continue;
        if (metrics.isNotEmpty && !metrics.contains(metric)) continue;
        final quality = _quality(sensor, now);
        final data = sensor == null
            ? List<double?>.filled(times.length, null)
            : (live ? sensor.liveValues : sensor.values).sublist(offset);
        if (quality != Quality.received && quality != Quality.cached) {
          data.last = null;
        }
        groups
            .putIfAbsent(metric, () => [])
            .add(
              Trace(
                metric: metric,
                room: room,
                colorIndex: index,
                sensor: sensor,
                times: times,
                values: data,
                quality: quality,
              ),
            );
      }
    }
  }

  final Snapshot snapshot;
  final bool cached;
  final devices = <Device>[];
  final sensors = <({Room room, Metric metric, SensorSeries sensor})>[];
  final groups = <Metric, List<Trace>>{};
  late final List<DateTime> times;

  Quality _quality(SensorSeries? sensor, DateTime now) {
    if (sensor == null) return Quality.unsupported;
    if (!sensor.device.connected) return Quality.offline;
    return switch (sensor.availability(now)) {
      Availability.current => cached ? Quality.cached : Quality.received,
      Availability.failed => Quality.failed,
      Availability.unavailable => Quality.missing,
      Availability.outdated => Quality.outdated,
      Availability.unsupported => Quality.unsupported,
    };
  }

  Iterable<Reading> get recent sync* {
    for (var i = times.length - 1; i >= 0; i--) {
      for (final traces in groups.values) {
        for (final trace in traces) {
          // A disconnected or unsupported channel has a current status, not
          // an endless list of invented missing packets.
          if (trace.values[i] == null && i != times.length - 1) continue;
          yield Reading(trace, i);
        }
      }
    }
  }
}
