import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';

export 'package:roomsense/features/telemetry/domain/trace.dart';

enum Window {
  five('5m', 5),
  fifteen('15m', 15),
  thirty('30m', 30),
  hour('1h', 60);

  const Window(this.label, this.minutes);
  final String label;
  final int minutes;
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
        final Iterable<SensorSeries?> channels = room.current(metric);
        for (final sensor
            in channels.isEmpty ? <SensorSeries?>[null] : channels) {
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
                  colorIndex:
                      index +
                      room
                          .channels(metric)
                          .indexWhere((s) => s == sensor)
                          .clamp(0, 12),
                  sensor: sensor,
                  times: times,
                  values: data,
                  quality: quality,
                ),
              );
        }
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
