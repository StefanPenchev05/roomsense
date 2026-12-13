import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';

import '../domain/history_range.dart';

/// The comparison, drill-down and export share the same raw observations.
/// Aggregation only changes the plotted series.
class HistoryReport {
  HistoryReport(
    this.snapshot, {
    required this.metric,
    DisplayFormat display = const DisplayFormat(Preferences()),
    required this.range,
    required Set<String> roomIds,
  }) {
    if (snapshot.timestamps.isEmpty) return;
    final timeline = snapshot.timestamps;
    final window = range.resolve(snapshot.syncedAt, display);
    final start = timeline.indexWhere((t) => !t.isBefore(window.start));
    final end = timeline.lastIndexWhere((t) => !t.isAfter(window.end)) + 1;
    if (start < 0 || start >= end) return;
    times = timeline.sublist(start, end);
    final duration =
        range.period?.duration ??
        window.end.difference(window.start) + const Duration(microseconds: 1);
    final previous = window.start.subtract(duration);
    final priorIndex = previous.isBefore(timeline.first)
        ? null
        : timeline.indexWhere((t) => !t.isBefore(previous));
    for (final (index, room) in snapshot.historyRooms.indexed) {
      if (roomIds.isNotEmpty && !roomIds.contains(room.id)) continue;
      final channels = room.channels(metric);
      if (channels.isEmpty) {
        unsupported.add(room);
        continue;
      }
      for (final sensor in channels) {
        if (sensor.intervals.isNotEmpty && !times.any(sensor.assignedAt)) {
          continue;
        }
        final values = sensor.values.sublist(start, end);
        traces.add(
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
            values: values,
            quality: values.last == null ? Quality.missing : Quality.received,
          ),
        );
        if (priorIndex != null && priorIndex < start) {
          final before = MeasurementStats.calculate(
            metric,
            sensor.values.getRange(priorIndex, start),
          );
          if (before != null) previousMeans[traces.last.key] = before.avg;
        }
      }
    }
  }

  final Snapshot snapshot;
  final Metric metric;
  final HistoryRange range;
  List<DateTime> times = const [];
  final traces = <Trace>[];
  final unsupported = <Room>[];
  final previousMeans = <String, double>{};
  late final statistics = MeasurementStats.forTraces(traces);
  late final int slots = traces.fold<int>(0, (n, t) => n + t.slots);
  int get missing => slots - (statistics?.count ?? 0);

  /// Iterate chronologically, including missing packets on supported channels.
  Iterable<Reading> get readings sync* {
    for (var i = 0; i < times.length; i++) {
      for (final trace in traces) {
        if (trace.sensor!.assignedAt(times[i])) yield Reading(trace, i);
      }
    }
  }

  /// Use the same boundaries as the chart when inspecting an average.
  Iterable<Reading> bucketReadings(Reading point) sync* {
    final trace = traces.firstWhere((t) => t.sensor == point.trace.sensor);
    final after = point.index == 0 ? null : point.trace.times[point.index - 1];
    for (var i = 0; i < times.length && !times[i].isAfter(point.time); i++) {
      if (trace.sensor!.assignedAt(times[i]) &&
          (after == null || times[i].isAfter(after))) {
        yield Reading(trace, i);
      }
    }
  }

  int get cachedPlots => _plots.length;
  void clearPlots() => _plots.clear();
  final _plots = <Resolution, List<Trace>>{};
  List<Trace> plot(Resolution resolution) =>
      _plots.putIfAbsent(resolution, () => _buildPlot(resolution));

  /// Each mean is labelled with the end of its interval.
  /// A bucket with no valid observations stays empty.
  List<Trace> _buildPlot(Resolution resolution) {
    final step = resolution.interval.inMicroseconds;
    if (step == 0 || times.length < 2) return traces;
    final span = times.last.difference(times.first).inMicroseconds;
    final count = (span / step).ceil();
    final ends = <int>[];
    final labels = <DateTime>[];
    var i = 0;
    for (var bucket = 1; bucket <= count; bucket++) {
      final until = times.first.add(Duration(microseconds: step * bucket));
      while (i < times.length && !times[i].isAfter(until)) {
        i++;
      }
      labels.add(until.isAfter(times.last) ? times.last : until);
      ends.add(i);
    }
    return [for (final trace in traces) _average(trace, labels, ends)];
  }

  Trace _average(Trace source, List<DateTime> labels, List<int> ends) {
    final averages = <double?>[];
    var start = 0;
    for (final end in ends) {
      final stats = MeasurementStats.calculate(
        metric,
        source.values.getRange(start, end),
      );
      averages.add(stats?.avg);
      start = end;
    }
    return Trace(
      metric: metric,
      room: source.room,
      colorIndex: source.colorIndex,
      sensor: source.sensor,
      times: labels,
      values: averages,
      quality: averages.last == null ? Quality.missing : Quality.received,
    );
  }
}
