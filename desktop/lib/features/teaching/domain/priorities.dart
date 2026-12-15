import 'dart:math' as math;

import 'package:roomsense/features/telemetry/domain/environment.dart';

enum Comparison {
  climate(Metric.temperature, Metric.humidity),
  air(Metric.temperature, Metric.co2),
  sound(Metric.temperature, Metric.noise),
  moistureAir(Metric.humidity, Metric.co2),
  moistureSound(Metric.humidity, Metric.noise),
  airSound(Metric.co2, Metric.noise);

  const Comparison(this.first, this.second);
  final Metric first, second;
}

/// Zero means equal. The sign selects the favoured criterion and the
/// magnitude selects one of the four verbal strengths on the Saaty scale.
class Priorities {
  Priorities([Map<Comparison, int> choices = const {}])
    : choices = Map.unmodifiable({
        for (final pair in Comparison.values) pair: choices[pair] ?? 0,
      }) {
    if (this.choices.values.any((v) => v.abs() > 4)) {
      throw const FormatException('Invalid comparison strength');
    }
  }

  final Map<Comparison, int> choices;
  double ratio(Metric a, Metric b) {
    if (a == b) return 1;
    final pair = Comparison.values.firstWhere(
      (p) => p.first == a && p.second == b || p.first == b && p.second == a,
    );
    final value = choices[pair]! * (pair.first == a ? 1 : -1);
    final strength = 1.0 + 2 * value.abs();
    return value < 0 ? 1 / strength : strength;
  }
}

/// Illustrative AHP preview only. No ranking or safety evaluation happens here.
class PriorityPreview {
  PriorityPreview(Priorities priorities) {
    const metrics = Metric.values;
    final n = metrics.length;
    final matrix = [
      for (final a in metrics)
        [for (final b in metrics) priorities.ratio(a, b)],
    ];
    // Power iteration on the positive reciprocal matrix.
    var vector = List.filled(n, 1.0 / n);
    double eigenvalue = 0;
    for (var k = 0; k < 32; k++) {
      final next = [
        for (final row in matrix)
          row.indexed.fold(0.0, (v, e) => v + e.$2 * vector[e.$1]),
      ];
      eigenvalue = next.reduce((a, b) => a + b);
      vector = [for (final v in next) v / eigenvalue];
    }
    weights = Map.unmodifiable({for (final m in metrics) m: vector[m.index]});
    // Four criteria, using 0.90 as the prototype random index.
    consistencyRatio = math.max(0, (eigenvalue - n) / (n - 1) / .90);
    if (!consistent) {
      // Identify the triangle that disagrees most with direct comparison.
      double worst = 0;
      for (final a in metrics) {
        for (final b in metrics.skip(a.index + 1)) {
          for (final c in metrics.skip(b.index + 1)) {
            final error = math
                .log(
                  priorities.ratio(a, b) *
                      priorities.ratio(b, c) /
                      priorities.ratio(a, c),
                )
                .abs();
            if (error > worst) {
              worst = error;
              conflict = {a, b, c};
            }
          }
        }
      }
    }
  }
  late final Map<Metric, double> weights;

  /// Largest remainders keep displayed weights at exactly 100.0%.
  late final Map<Metric, int> tenths = _apportion();
  Map<Metric, int> _apportion() {
    final parts = {
      for (final m in Metric.values) m: (1000 * weights[m]!).floor(),
    };
    double remainder(Metric m) => 1000 * weights[m]! - parts[m]!;
    final order = Metric.values.toList()
      ..sort((a, b) {
        final result = remainder(b).compareTo(remainder(a));
        return result == 0 ? a.index.compareTo(b.index) : result;
      });
    final extra = 1000 - parts.values.reduce((a, b) => a + b);
    for (final m in order.take(extra)) {
      parts[m] = parts[m]! + 1;
    }
    return Map.unmodifiable(parts);
  }

  late final double consistencyRatio;
  bool get consistent => consistencyRatio <= .10;
  Set<Metric> conflict = const {};
}
