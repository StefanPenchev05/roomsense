import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'health_controller.dart';
import 'health_widgets.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

class Performance extends StatelessWidget {
  const Performance({super.key});
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final history = model.log.history;
    final i = model.indicator;
    final period = model.period;
    final window = PerformanceWindow(
      history,
      period,
      history.lastOrNull?.time ?? DateTime.now(),
    );
    final stats = window.stats(i);
    final theme = Theme.of(context);
    String fmt(double v) => i.format(context, v);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  ChoiceButton<Indicator>(
                    label: context.tr(i.label),
                    icon: i.icon,
                    hint: context.tr('Performance metric'),
                    choices: {
                      for (final x in Indicator.values) x: context.tr(x.label),
                    },
                    selected: i,
                    onSelect: (v) =>
                        model.select(HealthTab.performance, metric: v),
                  ),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final p in Period.values)
                        ChoiceChip(
                          label: Text(context.tr(p.label)),
                          selected: p == period,
                          showCheckmark: false,
                          onSelected: (_) =>
                              model.select(HealthTab.performance, window: p),
                        ),
                    ],
                  ),
                ],
              ),
              gap,
              if (stats == null)
                Text(
                  context.tr('No performance history'),
                  style: theme.textTheme.bodyMedium,
                )
              else ...[
                Facts({
                  'Minimum': fmt(stats.min),
                  'Average': fmt(stats.mean),
                  'Maximum': fmt(stats.max),
                  'Largest change':
                      (stats.delta > 0 ? '+' : '') +
                      i.format(context, stats.delta, difference: true),
                }, columns: 4),
                gap,
                _Plot(
                  key: ValueKey((i, period)),
                  indicator: i,
                  samples: window.samples,
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr('Peak at {0}', {'0': stamp(context, stats.peak)}),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelTitle(context.tr('Service availability')),
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'Share of known checks that were operational or degraded. Gaps indicate unknown status.',
                ),
                style: theme.textTheme.bodySmall,
              ),
              gap,
              for (final c in Component.values) _Availability(c, window),
            ],
          ),
        ),
      ],
    );
  }
}

class _Availability extends StatelessWidget {
  const _Availability(this.c, this.window);
  final Component c;
  final PerformanceWindow window;
  @override
  Widget build(BuildContext context) {
    final ratio = window.availability(c);
    final theme = Theme.of(context);
    final samples = window.samples;
    final count = math.min(52, samples.length);
    final status = <ServiceState>[];
    for (var k = 0; k < count; k++) {
      final states = samples
          .getRange(
            k * samples.length ~/ count,
            (k + 1) * samples.length ~/ count,
          )
          .map((s) => s.state(c));
      status.add(
        states.contains(ServiceState.unavailable)
            ? ServiceState.unavailable
            : states.contains(ServiceState.degraded)
            ? ServiceState.degraded
            : states.contains(ServiceState.unknown)
            ? ServiceState.unknown
            : ServiceState.operational,
      );
    }
    final bar = Row(
      children: [
        for (final state in status)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Container(
                height: 14,
                decoration: BoxDecoration(
                  color: state == ServiceState.unknown
                      ? theme.colorScheme.outlineVariant
                      : state.condition.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
      ],
    );
    final label = Text(context.tr(c.label), style: theme.textTheme.bodyMedium);
    final percentage = Text(
      ratio == null ? '—' : '${number(context, ratio)}%',
      style: theme.textTheme.titleSmall,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: LayoutBuilder(
        builder: (context, b) =>
            b.maxWidth > 590 * MediaQuery.textScalerOf(context).scale(1)
            ? Row(
                children: [
                  SizedBox(width: b.maxWidth * .28, child: label),
                  Expanded(child: bar),
                  SizedBox(
                    width: b.maxWidth * .16,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: percentage,
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: label),
                      percentage,
                    ],
                  ),
                  const SizedBox(height: 6),
                  bar,
                ],
              ),
      ),
    );
  }
}

class _Plot extends StatefulWidget {
  const _Plot({super.key, required this.indicator, required this.samples});
  final Indicator indicator;
  final List<HealthPoint> samples;
  @override
  State<_Plot> createState() => _PlotState();
}

class _PlotState extends State<_Plot> {
  int? index;
  @override
  Widget build(BuildContext context) {
    final data = widget.samples;
    final theme = Theme.of(context);
    final i = widget.indicator;
    final selected = (index ?? data.length - 1).clamp(0, data.length - 1);
    String describe(int j) {
      final point = data[j];
      return '${stamp(context, point.time)}  ·  ${i.format(context, point[i])}';
    }

    final text = describe(selected);
    final (lo, hi) = _bounds(data.map((p) => p[i]).whereType<double>(), i);
    void move(int delta) =>
        setState(() => index = (selected + delta).clamp(0, data.length - 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: theme.textTheme.labelLarge),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 72,
              height: 218,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var j = 4; j >= 0; j--)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        i.format(context, lo + (hi - lo) * j / 4),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                      move(-1),
                  const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                      move(1),
                },
                child: Focus(
                  child: Semantics(
                    value: text,
                    label: context.tr(i.label),
                    increasedValue: selected < data.length - 1
                        ? describe(selected + 1)
                        : null,
                    decreasedValue: selected > 0
                        ? describe(selected - 1)
                        : null,
                    onIncrease: selected < data.length - 1
                        ? () => move(1)
                        : null,
                    onDecrease: selected > 0 ? () => move(-1) : null,
                    child: LayoutBuilder(
                      builder: (context, b) {
                        void at(double x) {
                          final time =
                              data.first.time.microsecondsSinceEpoch +
                              (data.last.time
                                      .difference(data.first.time)
                                      .inMicroseconds *
                                  x /
                                  b.maxWidth);
                          var best = 0;
                          for (var j = 1; j < data.length; j++) {
                            if ((data[j].time.microsecondsSinceEpoch - time)
                                    .abs() <
                                (data[best].time.microsecondsSinceEpoch - time)
                                    .abs()) {
                              best = j;
                            }
                          }
                          if (best != index) setState(() => index = best);
                        }

                        return MouseRegion(
                          cursor: SystemMouseCursors.precise,
                          onHover: (e) => at(e.localPosition.dx),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (e) {
                              Focus.of(context).requestFocus();
                              at(e.localPosition.dx);
                            },
                            onHorizontalDragUpdate: (e) =>
                                at(e.localPosition.dx),
                            child: SizedBox(
                              height: 205,
                              child: Trace(data, i, selected: selected),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 6,
          children: [
            for (final p in [data.first, data.last])
              Text(
                '${context.display.date(p.time, short: true)} · ${context.display.clock(p.time)}',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ],
    );
  }
}

class Trace extends StatelessWidget {
  const Trace(this.samples, this.indicator, {super.key, this.selected});
  final Indicator indicator;
  final List<HealthPoint> samples;
  final int? selected;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TracePainter(
      samples,
      indicator,
      indicator.color(context),
      Theme.of(context).colorScheme.outlineVariant,
      selected,
    ),
  );
}

(double, double) _bounds(Iterable<double> values, Indicator metric) {
  final low = values.reduce(math.min), high = values.reduce(math.max);
  final pad = math.max((high - low) * .12, metric.unit == '%' ? 2.0 : 1.0);
  return (
    math.max(0.0, low - pad),
    metric.unit == '%' ? math.min(100.0, high + pad) : high + pad,
  );
}

class _TracePainter extends CustomPainter {
  _TracePainter(this.data, this.metric, this.ink, this.grid, this.selected);
  final List<HealthPoint> data;
  final Indicator metric;
  final Color ink, grid;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final values = data.map((p) => p[metric]).whereType<double>();
    if (values.isEmpty) return;
    final (lo, hi) = _bounds(values, metric);
    final duration = math.max(
      1,
      data.last.time.difference(data.first.time).inMicroseconds,
    );
    double x(int j) =>
        data[j].time.difference(data.first.time).inMicroseconds /
        duration *
        size.width;
    if (selected != null) {
      for (var j = 0; j <= 4; j++) {
        final y = size.height * j / 4;
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()..color = grid,
        );
      }
    }
    final line = Paint()
      ..color = ink
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [ink.withValues(alpha: .21), ink.withValues(alpha: .01)],
      ).createShader(Offset.zero & size);
    Path? path;
    double start = 0, end = 0;
    Offset? cursor;
    void finish() {
      if (path == null) return;
      canvas.drawPath(path!, line);
      canvas.drawPath(
        path!
          ..lineTo(end, size.height)
          ..lineTo(start, size.height)
          ..close(),
        fill,
      );
      path = null;
    }

    for (var j = 0; j < data.length; j++) {
      final v = data[j][metric];
      if (v == null) {
        finish();
        continue;
      }
      final y = size.height * (hi - v) / (hi - lo);
      end = x(j);
      if (path == null) {
        start = end;
        path = Path()..moveTo(end, y);
      } else {
        path!.lineTo(end, y);
      }
      if (j == selected) cursor = Offset(end, y);
    }
    finish();
    if (selected != null) {
      final dx = x(selected!);
      canvas.drawLine(
        Offset(dx, 0),
        Offset(dx, size.height),
        Paint()..color = ink.withValues(alpha: .45),
      );
      if (cursor != null) canvas.drawCircle(cursor, 4, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      data != old.data ||
      metric != old.metric ||
      ink != old.ink ||
      selected != old.selected ||
      grid != old.grid;
}
