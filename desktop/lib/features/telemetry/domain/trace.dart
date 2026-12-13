import 'dart:math' as math;

import 'environment.dart';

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
  late final statistics = MeasurementStats.calculate(metric, values);
}

/// Population statistics over received observations only.
class MeasurementStats {
  const MeasurementStats._(
    this.min,
    this.avg,
    this.max,
    this.count,
    this.warnings,
    this.critical,
    this.deviation,
  );

  final double min, avg, max, deviation;
  final int count, warnings, critical;
  int get violations => warnings + critical;
  double get healthyPercent => 100 * (count - violations) / count;

  static MeasurementStats? calculate(Metric metric, Iterable<double?> values) {
    var min = double.infinity;
    var max = double.negativeInfinity;
    var mean = 0.0, sumSquares = 0.0;
    var count = 0, warnings = 0, critical = 0;
    for (final value in values.nonNulls) {
      if (value < min) min = value;
      if (value > max) max = value;
      final state = metric.evaluate(value);
      if (state == Condition.warning) warnings++;
      if (state == Condition.critical) critical++;
      count++;
      final delta = value - mean;
      mean += delta / count;
      sumSquares += delta * (value - mean);
    }
    return count == 0
        ? null
        : MeasurementStats._(
            min,
            mean,
            max,
            count,
            warnings,
            critical,
            math.sqrt(sumSquares / count),
          );
  }
}
