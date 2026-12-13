import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';

import 'telemetry_widgets.dart';

Color traceColor(Trace trace, Brightness brightness) {
  const palette = [
    Color(0xFF3876FA),
    Color(0xFF9060E9),
    Color(0xFF0AA895),
    Color(0xFFED892B),
    Color(0xFFE55191),
    Color(0xFF5595B8),
  ];
  final source = trace.sensor;
  final channel = source == null
      ? 0
      : trace.room.channels(trace.metric).indexOf(source);
  final color =
      palette[(trace.colorIndex + (channel < 0 ? 0 : channel)) %
          palette.length];
  return brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, .24)!
      : color;
}

/// Time is mapped by actual packet timestamps, including partial intervals.
class TelemetryPlot extends StatefulWidget {
  const TelemetryPlot({
    super.key,
    required this.traces,
    this.highlightedRoom,
    this.historical = false,
    required this.onInspect,
  });
  final List<Trace> traces;
  final String? highlightedRoom;
  final bool historical;
  final ValueChanged<Reading> onInspect;
  @override
  State<TelemetryPlot> createState() => _TelemetryPlotState();
}

class _TelemetryPlotState extends State<TelemetryPlot> {
  int? _cursor;
  int _line = 0;
  final _focus = FocusNode();

  @override
  void didUpdateWidget(TelemetryPlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.traces.length != widget.traces.length ||
        oldWidget.traces.first.times.length !=
            widget.traces.first.times.length ||
        oldWidget.traces.first.metric != widget.traces.first.metric) {
      _line = 0;
      _cursor = null;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final traces = widget.traces;
    final selected = traces.indexWhere(
      (trace) => trace.key == widget.highlightedRoom,
    );
    final metric = traces.first.metric;
    final times = traces.first.times;
    final end = times.length - 1;
    final index = _cursor;
    final reading = Reading(traces[_line], index ?? end);
    final timeLabel = widget.historical
        ? context.display.timestamp(reading.time)
        : context.display.clock(reading.time, seconds: true);
    final label = index == null
        ? context.tr(
            '{0} chart. Use left and right for time, up and down for rooms, Enter for details.',
            {'0': context.tr(metric.label)},
          )
        : '${reading.trace.label}, $timeLabel, ${reading.value == null ? context.tr(reading.quality.label) : context.display.format(metric, reading.value!)}';
    void move(int delta, int line) => setState(() {
      _cursor = ((_cursor ?? end) + delta).clamp(0, end);
      _line = (_line + line).clamp(0, traces.length - 1);
    });
    return LayoutBuilder(
      builder: (context, bounds) {
        final plot = _Scale(
          traces,
          context.display,
          Rect.fromLTRB(
            context.prefs.get(Pref.decimals) == 2 ? 56 : 40,
            11,
            bounds.maxWidth - 9,
            bounds.maxHeight - 25,
          ),
        );
        void pointAt(Offset offset) {
          final next = plot.nearest(offset.dx);
          var distance = double.infinity;
          var line = _line;
          for (final (i, trace) in traces.indexed) {
            final value = trace.values[next];
            if (value == null) continue;
            final dy = (offset.dy - plot.y(value)).abs();
            if (dy < distance) {
              distance = dy;
              line = i;
            }
          }
          if (_cursor != next || _line != line) {
            setState(() {
              _cursor = next;
              _line = line;
            });
          }
        }

        return Semantics(
          label: label,
          onIncrease: () => move(1, 0),
          onDecrease: () => move(-1, 0),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  move(-1, 0),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  move(1, 0),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  move(0, -1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  move(0, 1),
              const SingleActivator(LogicalKeyboardKey.enter): () =>
                  widget.onInspect(reading),
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  setState(() => _cursor = null),
            },
            child: Focus(
              focusNode: _focus,
              onFocusChange: (focused) =>
                  setState(() => _cursor = focused ? _cursor ?? end : null),
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                onHover: (event) => pointAt(event.localPosition),
                onExit: (_) => setState(() => _cursor = null),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    _focus.requestFocus();
                    pointAt(details.localPosition);
                  },
                  onTapUp: (details) {
                    pointAt(details.localPosition);
                    widget.onInspect(Reading(traces[_line], _cursor!));
                  },
                  onHorizontalDragUpdate: (details) =>
                      pointAt(details.localPosition),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _Lines(
                          context.display,
                          plot,
                          theme,
                          index,
                          index == null ? selected : _line,
                        ),
                      ),
                      if (index != null)
                        Positioned(
                          top: 0,
                          left: index < end / 2 ? null : 40,
                          right: index < end / 2 ? 0 : null,
                          child: IgnorePointer(
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth: bounds.maxWidth - 42,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: .95,
                                ),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                '$timeLabel · ${reading.trace.label}\n${reading.value == null ? context.tr(reading.quality.label) : context.display.format(metric, reading.value!)}',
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

class _Scale {
  _Scale(this.traces, DisplayFormat display, this.rect) {
    final ranges = traces.map((trace) => trace.statistics).nonNulls;
    final min = ranges.map((s) => s.min).reduce(math.min);
    final max = ranges.map((s) => s.max).reduce(math.max);
    final step = switch (metric) {
      Metric.temperature => display.digits(metric) == 0 ? 1.0 : .2,
      Metric.co2 => 10.0,
      _ => 1.0,
    };
    final padding = math.max(step * .5, (max - min) * .09);
    low = ((min - padding) / step).floor() * step;
    interval = math.max(
      step,
      ((max + padding - low) / (4 * step)).ceil() * step,
    );
  }
  final List<Trace> traces;
  final Rect rect;
  Metric get metric => traces.first.metric;
  List<DateTime> get times => traces.first.times;
  late final double low;
  late final double interval;
  double y(double value) =>
      rect.bottom - (value - low) * rect.height / (4 * interval);
  double x(int index) {
    final span = times.last.difference(times.first).inMicroseconds;
    return span == 0
        ? rect.right
        : rect.left +
              rect.width *
                  times[index].difference(times.first).inMicroseconds /
                  span;
  }

  int nearest(double target) {
    var a = 0, b = times.length - 1;
    while (a < b) {
      final mid = (a + b) ~/ 2;
      if (x(mid) < target) {
        a = mid + 1;
      } else {
        b = mid;
      }
    }
    return a > 0 && target - x(a - 1) < x(a) - target ? a - 1 : a;
  }
}

class _Lines extends CustomPainter {
  final DisplayFormat display;
  _Lines(this.display, this.scale, this.theme, this.cursor, this.highlight);
  final _Scale scale;
  final ThemeData theme;
  final int? cursor;
  final int highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = scale.rect;
    final metric = scale.metric;
    final end = scale.times.length - 1;
    void label(String text, double x, double y, double anchor) {
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: text,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
      )..layout();
      painter.paint(
        canvas,
        Offset(x - anchor * painter.width, y - painter.height / 2),
      );
      painter.dispose();
    }

    void dashed(double y, Color color, double width) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1;
      for (double x = rect.left; x < rect.right; x += width * 2) {
        canvas.drawLine(Offset(x, y), Offset(x + width, y), paint);
      }
    }

    for (var i = 0; i <= 4; i++) {
      final v = scale.low + i * scale.interval;
      final y = scale.y(v);
      dashed(y, theme.colorScheme.outlineVariant, 2.4);
      label(
        display
            .format(
              metric,
              v,
              units: metric == Metric.humidity || metric == Metric.temperature,
            )
            .replaceAll('°C', '°')
            .replaceAll('°F', '°'),
        rect.left - 8,
        y,
        1,
      );
    }
    final multiDay =
        scale.times.last.difference(scale.times.first).inHours >= 18;
    final ticks = end == 0
        ? 1
        : multiDay
        ? (rect.width / (display.use24 ? 135 : 162)).floor().clamp(1, 6)
        : !display.use24
        ? (rect.width / 92).floor().clamp(1, 6)
        : rect.width < 260
        ? 2
        : rect.width < 540
        ? 3
        : 6;
    for (var i = 0; i <= ticks; i++) {
      if (end == 0 && i == 0) continue;
      final time = scale.times.first.add(
        Duration(
          microseconds:
              (scale.times.last.difference(scale.times.first).inMicroseconds *
                      i /
                      ticks)
                  .round(),
        ),
      );
      label(
        multiDay && rect.width >= 200
            ? '${display.date(time, short: true)} · ${display.clock(time)}'
            : display.clock(time),
        rect.left + rect.width * i / ticks,
        rect.bottom + 16,
        i == 0
            ? 0
            : i == ticks
            ? 1
            : .5,
      );
    }
    // Apply each version only over its effective time span. A common
    // shaded range would misrepresent rooms with differing thresholds.
    final rooms = scale.traces.map((t) => t.room).toSet();
    final first = scale.times.first, last = scale.times.last;
    final boundaries = <DateTime>{
      first,
      for (final room in rooms)
        for (final revision in room.limits)
          if (revision.since.isAfter(first) && revision.since.isBefore(last))
            revision.since,
    }.toList()..sort();
    double x(DateTime t) => first == last
        ? rect.left
        : rect.left +
              rect.width *
                  t.difference(first).inMicroseconds /
                  last.difference(first).inMicroseconds;
    for (final (index, time) in boundaries.indexed) {
      final limits = rooms.map((room) => room.bands(metric, time)).toSet();
      if (limits.length != 1) continue;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(
          x(time),
          rect.top,
          index + 1 < boundaries.length ? x(boundaries[index + 1]) : rect.right,
          rect.bottom,
        ),
      );
      final (lc, lw, hw, hc) = limits.single;
      // Shade only the visible parts of the configured warning and critical bands.
      for (final (limit, upper, condition) in [
        (lw, false, Condition.warning),
        (hw, true, Condition.warning),
        (lc, false, Condition.critical),
        (hc, true, Condition.critical),
      ]) {
        if (!upper && !metric.twoSided) continue;
        final y = scale.y(limit);
        if (upper ? y <= rect.top : y >= rect.bottom) continue;
        final clamped = y.clamp(rect.top, rect.bottom);
        final area = Rect.fromLTRB(
          rect.left,
          upper ? rect.top : clamped,
          rect.right,
          upper ? clamped : rect.bottom,
        );
        canvas.drawRect(
          area,
          Paint()..color = condition.color.withValues(alpha: .085),
        );
        if (clamped == y) dashed(y, condition.color.withValues(alpha: .8), 4);
      }
      canvas.restore();
    }
    if (cursor != null) {
      final x = scale.x(cursor!);
      canvas.drawLine(
        Offset(x, rect.top),
        Offset(x, rect.bottom),
        Paint()..color = theme.colorScheme.outline.withValues(alpha: .65),
      );
    }
    for (final (line, trace) in scale.traces.indexed) {
      final color = traceColor(trace, theme.brightness);
      final emphasized = highlight < 0 || highlight == line;
      final path = Path();
      var connected = false;
      for (var i = 0; i <= end; i++) {
        final value = trace.values[i];
        if (value == null) {
          connected = false;
          continue;
        }
        final x = scale.x(i), y = scale.y(value);
        if (connected) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
        }
        if (!connected && (i == end || trace.values[i + 1] == null)) {
          canvas.drawCircle(Offset(x, y), 2, Paint()..color = color);
        }
        connected = true;
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = emphasized ? color : color.withValues(alpha: .3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = emphasized ? 2.1 : 1.6
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      final mark = cursor ?? end;
      final value = trace.values[mark];
      if (value != null && emphasized) {
        final position = Offset(scale.x(mark), scale.y(value));
        canvas.drawCircle(
          position,
          6,
          Paint()..color = color.withValues(alpha: .2),
        );
        canvas.drawCircle(position, 3.8, Paint()..color = color);
        canvas.drawCircle(
          position,
          1.65,
          Paint()..color = theme.colorScheme.surface,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.display != display ||
      old.scale.traces != scale.traces ||
      old.scale.rect != scale.rect ||
      old.theme != theme ||
      old.cursor != cursor ||
      old.highlight != highlight;
}
