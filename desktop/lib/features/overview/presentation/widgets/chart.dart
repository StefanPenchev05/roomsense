import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/overview_report.dart';
import '../overview_controller.dart';

class TrendPanel extends StatelessWidget {
  const TrendPanel({
    super.key,
    required this.controller,
    required this.trend,
    required this.onAnalytics,
  });
  final OverviewController controller;
  final Trend trend;
  final VoidCallback onAnalytics;

  String _changeTime(BuildContext context, DateTime time) =>
      trend.period == Period.week
      ? '${context.display.date(time, short: true)} ${context.display.clock(time)}'
      : context.display.clock(time);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metric = trend.metric;
    final change = trend.change;
    return Panel(
      padding: const EdgeInsets.fromLTRB(19, 16, 19, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PopupMenuButton<Metric>(
                tooltip: context.tr('Change measurement'),
                initialValue: metric,
                onSelected: controller.selectMetric,
                itemBuilder: (_) => [
                  for (final item in Metric.values)
                    PopupMenuItem(
                      value: item,
                      child: Row(
                        children: [
                          Icon(item.icon, size: 17, color: item.color),
                          const SizedBox(width: 8),
                          Text(context.tr(item.label)),
                        ],
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          context.tr('{0} trend', {
                            '0': context.tr(metric.label),
                          }),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 17,
                            letterSpacing: -.45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        LucideIcons.chevronDown,
                        size: 16,
                        color: theme.colorScheme.outline,
                      ),
                    ],
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Wrap(
                    children: [
                      for (final period in Period.values)
                        Semantics(
                          button: true,
                          selected: period == trend.period,
                          child: Material(
                            color: period == trend.period
                                ? theme.colorScheme.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                            elevation: period == trend.period ? 1 : 0,
                            shadowColor: const Color(0x30203250),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(7),
                              onTap: () => controller.selectPeriod(period),
                              child: Container(
                                alignment: Alignment.center,
                                constraints: const BoxConstraints(
                                  minHeight: 26,
                                ),
                                width: 43,
                                child: Text(
                                  context.tr(period.label),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: period == trend.period
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (trend.hasData) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 5,
              children: [
                for (final (label, value) in [
                  ('Min', trend.minimum),
                  (context.tr('Avg'), trend.average),
                  ('Max', trend.maximum),
                ])
                  Text.rich(
                    TextSpan(
                      text: '$label  ',
                      style: theme.textTheme.bodySmall,
                      children: [
                        TextSpan(
                          text: context.display.format(metric, value),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(height: 172, child: _InteractivePlot(trend: trend)),
          ] else
            SizedBox(
              height: 210,
              child: Center(
                child: Text(
                  trend.availability == Availability.unsupported
                      ? context.tr('No {0} sensor installed', {
                          '0': context.tr(metric.label).toLowerCase(),
                        })
                      : context.tr('No readings in this period'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              change == null
                  ? Text(
                      trend.hasData
                          ? context.tr('No significant changes')
                          : context.tr('No trend available'),
                      style: theme.textTheme.bodySmall,
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.circle, size: 10, color: metric.color),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            context.tr('{0}{1} in 30 min · {2}', {
                              '0': change.delta > 0 ? '+' : '',
                              '1': context.display.format(
                                metric,
                                change.delta,
                                difference: true,
                              ),
                              '2': _changeTime(
                                context,
                                trend.points[change.index].time,
                              ),
                            }),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
              LinkButton(context.tr('Analytics'), onAnalytics),
            ],
          ),
        ],
      ),
    );
  }
}

class _InteractivePlot extends StatefulWidget {
  const _InteractivePlot({required this.trend});
  final Trend trend;
  @override
  State<_InteractivePlot> createState() => _InteractivePlotState();
}

class _InteractivePlotState extends State<_InteractivePlot> {
  int? _cursor;
  final _focus = FocusNode();

  @override
  void didUpdateWidget(_InteractivePlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trend.period != oldWidget.trend.period ||
        widget.trend.metric != oldWidget.trend.metric) {
      _cursor = null;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _move(int step) => setState(() {
    final end = widget.trend.points.length - 1;
    _cursor = ((_cursor ?? end) + step).clamp(0, end);
  });

  @override
  Widget build(BuildContext context) {
    final trend = widget.trend;
    final theme = Theme.of(context);
    final end = trend.points.length - 1;
    final index = _cursor?.clamp(0, end);
    final point = index == null ? null : trend.points[index];
    final value = point?.value;
    final description = point == null
        ? context.tr('{0}, {1}. Use arrow keys to inspect readings.', {
            '0': context.tr(trend.metric.label),
            '1': context.tr(trend.period.label),
          })
        : '${context.display.timestamp(point.time)} · ${value == null ? context.tr('No data') : context.display.format(trend.metric, value)}';
    return LayoutBuilder(
      builder: (context, bounds) {
        final plot = Rect.fromLTRB(
          context.prefs.get(Pref.decimals) == 2 ? 56 : 40,
          10,
          bounds.maxWidth - 8,
          bounds.maxHeight - 28,
        );
        void inspect(Offset position) {
          final next = ((position.dx - plot.left) / plot.width * end)
              .round()
              .clamp(0, end);
          if (next != _cursor) setState(() => _cursor = next);
        }

        return Semantics(
          label: description,
          onIncrease: () => _move(1),
          onDecrease: () => _move(-1),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _move(-1),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  setState(() => _cursor = null),
            },
            child: Focus(
              focusNode: _focus,
              onFocusChange: (focused) =>
                  setState(() => _cursor = focused ? _cursor ?? end : null),
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                onHover: (event) => inspect(event.localPosition),
                onExit: (_) => setState(() => _cursor = null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (event) {
                    _focus.requestFocus();
                    inspect(event.localPosition);
                  },
                  onHorizontalDragUpdate: (event) =>
                      inspect(event.localPosition),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _PlotPainter(
                          trend,
                          theme,
                          plot,
                          index,
                          context.display,
                        ),
                      ),
                      if (index != null)
                        Positioned(
                          top: 0,
                          left: index < end / 2 ? null : 42,
                          right: index < end / 2 ? 0 : null,
                          child: IgnorePointer(
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth: bounds.maxWidth - 46,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 7,
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: .95,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                description,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.surface,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlotPainter extends CustomPainter {
  _PlotPainter(this.trend, this.theme, this.plot, this.cursor, this.display);
  final DisplayFormat display;
  final Trend trend;
  final ThemeData theme;
  final Rect plot;
  final int? cursor;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = theme.colorScheme.outlineVariant
      ..strokeWidth = 1;
    final metric = trend.metric;
    final step = metric == Metric.temperature
        ? (display.digits(metric) == 0 ? 1.0 : .5)
        : metric == Metric.co2
        ? 25.0
        : 1.0;
    final low = (trend.minimum / step).floor() * step;
    final interval = math.max(
      step,
      ((trend.maximum - low) / (4 * step)).ceil() * step,
    );
    void label(String text, double x, double y, double anchor) {
      final tp = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: text,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
      )..layout();
      tp.paint(canvas, Offset(x - tp.width * anchor, y - tp.height / 2));
      tp.dispose();
    }

    for (var i = 0; i <= 4; i++) {
      final y = plot.bottom - plot.height * i / 4;
      for (var x = plot.left; x < plot.right; x += 6) {
        canvas.drawLine(Offset(x, y), Offset(x + 3, y), grid);
      }
      label(
        display
            .format(
              metric,
              low + interval * i,
              units: metric == Metric.humidity || metric == Metric.temperature,
            )
            .replaceAll('°C', '°')
            .replaceAll('°F', '°'),
        plot.left - 8,
        y,
        1,
      );
    }
    final ticks = !display.use24 && trend.period != Period.week
        ? (plot.width / 88).floor().clamp(1, 6)
        : plot.width < 300
        ? 2
        : plot.width < 440
        ? 4
        : trend.period == Period.week
        ? 7
        : 6;
    for (var i = 0; i <= ticks; i++) {
      final sample =
          trend.points[((trend.points.length - 1) * i / ticks).round()];
      final time = sample.time;
      label(
        trend.period == Period.week
            ? display.date(time, short: true)
            : display.clock(time),
        plot.left + i * plot.width / ticks,
        plot.bottom + 18,
        i == 0
            ? 0
            : i == ticks
            ? 1
            : .5,
      );
    }
    _drawSeries(canvas, trend, plot, low, low + 4 * interval, cursor: cursor);
  }

  @override
  bool shouldRepaint(_PlotPainter old) =>
      old.display != display ||
      old.trend != trend ||
      old.cursor != cursor ||
      old.plot != plot ||
      old.theme != theme;
}

class SparkPainter extends CustomPainter {
  SparkPainter(this.trend);
  final Trend trend;
  @override
  void paint(Canvas canvas, Size size) {
    if (!trend.hasData) return;
    _drawSeries(
      canvas,
      trend,
      Rect.fromLTWH(1, 4, size.width - 6, size.height - 9),
      trend.minimum,
      trend.maximum,
      small: true,
    );
  }

  @override
  bool shouldRepaint(SparkPainter old) => old.trend != trend;
}

void _drawSeries(
  Canvas canvas,
  Trend trend,
  Rect plot,
  double low,
  double high, {
  bool small = false,
  int? cursor,
}) {
  final color = trend.metric.color;
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..strokeWidth = small ? 1.9 : 2.6;
  final fill = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [color.withValues(alpha: .24), color.withValues(alpha: .01)],
    ).createShader(plot);
  final end = trend.points.length - 1;
  double x(int index) => plot.left + (end == 0 ? 1 : index / end) * plot.width;
  Offset coord(int i) => Offset(
    x(i),
    high == low
        ? plot.center.dy
        : plot.bottom -
              (trend.points[i].value! - low) / (high - low) * plot.height,
  );
  void marker(Offset p) {
    canvas.drawCircle(
      p,
      small ? 4.5 : 8,
      Paint()..color = color.withValues(alpha: .18),
    );
    canvas.drawCircle(p, small ? 2.6 : 5, Paint()..color = color);
    if (!small) canvas.drawCircle(p, 2, Paint()..color = Colors.white);
  }

  Path? path;
  Offset? previous;
  var startX = 0.0;
  void finish() {
    if (path == null) return;
    canvas.drawPath(path!, line);
    path!
      ..lineTo(previous!.dx, plot.bottom)
      ..lineTo(startX, plot.bottom)
      ..close();
    canvas.drawPath(path!, fill);
    if (previous.dx == startX) marker(previous);
    path = null;
  }

  for (var i = 0; i <= end; i++) {
    if (trend.points[i].value == null) {
      finish();
      continue;
    }
    final point = coord(i);
    if (path == null) {
      path = Path()..moveTo(point.dx, point.dy);
      startX = point.dx;
    } else {
      final middle = (previous! + point) / 2;
      path!.quadraticBezierTo(previous.dx, previous.dy, middle.dx, middle.dy);
    }
    previous = point;
    if (i == end || trend.points[i + 1].value == null) {
      path!.lineTo(point.dx, point.dy);
    }
  }
  finish();
  final index = cursor ?? end;
  if (cursor != null) {
    canvas.drawLine(
      Offset(x(index), plot.top),
      Offset(x(index), plot.bottom),
      Paint()..color = color.withValues(alpha: .45),
    );
  }
  if (trend.points[index].value != null) marker(coord(index));
  if (!small && cursor == null && trend.change != null) {
    final point = coord(trend.change!.index);
    canvas.drawCircle(point, 4, Paint()..color = Colors.white);
    canvas.drawCircle(point, 4, line..strokeWidth = 2);
  }
}
