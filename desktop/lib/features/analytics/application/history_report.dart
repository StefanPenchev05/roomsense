import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';

import '../domain/history_range.dart';

/// The comparison, drill-down and export share the same raw observations.
/// Aggregation only changes the plotted series.
class HistoryReport {
  HistoryReport(
    this.snapshot, {
    required this.metric,
    required this.range,
    required Set<String> roomIds,
  }) {
    if (snapshot.timestamps.isEmpty) return;
    final timeline = snapshot.timestamps;
    final window = range.resolve(snapshot.syncedAt);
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
    for (final (index, room) in snapshot.rooms.indexed) {
      if (roomIds.isNotEmpty && !roomIds.contains(room.id)) continue;
      final sensor = room.sensors[metric];
      if (sensor == null) {
        unsupported.add(room);
        continue;
      }
      final values = sensor.values.sublist(start, end);
      traces.add(
        Trace(
          metric: metric,
          room: room,
          colorIndex: index,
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
        if (before != null) previousMeans[room.id] = before.avg;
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
  late final statistics = MeasurementStats.calculate(
    metric,
    traces.expand((trace) => trace.values),
  );
  int get slots => times.length * traces.length;
  int get missing => slots - (statistics?.count ?? 0);

  /// Iterate chronologically, including missing packets on supported channels.
  Iterable<Reading> get readings sync* {
    for (var i = 0; i < times.length; i++) {
      for (final trace in traces) {
        yield Reading(trace, i);
      }
    }
  }

  /// Each mean is anchored to the last observed timestamp in its interval.
  /// A bucket with no valid observations stays empty.
  List<Trace> plot(Resolution resolution) {
    final step = resolution.interval.inMicroseconds;
    if (step == 0 || times.length < 2) return traces;
    final span = times.last.difference(times.first).inMicroseconds;
    final count = (span / step).ceil().clamp(1, times.length);
    final ends = <int>[];
    var i = 0;
    for (var bucket = 1; bucket <= count; bucket++) {
      final until = times.first.add(Duration(microseconds: step * bucket));
      while (i < times.length && !times[i].isAfter(until)) {
        i++;
      }
      ends.add(i);
    }
    final labels = [for (final end in ends) times[end - 1]];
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
