import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_plot.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/monitoring_report.dart';
import '../monitoring_scope.dart';
import 'inspection.dart';

class ComparisonCard extends StatefulWidget {
  const ComparisonCard(this.traces, {super.key});
  final List<Trace> traces;

  @override
  State<ComparisonCard> createState() => _ComparisonCardState();
}

class _ComparisonCardState extends State<ComparisonCard> {
  String? _highlightRoom;
  void _highlight(Trace trace, bool active) {
    if (!active && _highlightRoom != trace.key) return;
    setState(() => _highlightRoom = active ? trace.key : null);
  }

  @override
  Widget build(BuildContext context) {
    final traces = widget.traces;
    final metric = traces.first.metric;
    final historyLabel = context.tr('Explore {0} history', {
      '0': context.tr(metric.label),
    });
    final theme = Theme.of(context);
    final current = traces.map((t) => t.latest);
    final critical = current
        .where((r) => r.condition == Condition.critical)
        .length;
    final warnings = current
        .where((r) => r.condition == Condition.warning)
        .length;
    final unknown = current
        .where((r) => r.condition == Condition.unknown)
        .length;
    final condition = critical > 0
        ? Condition.critical
        : warnings > 0
        ? Condition.warning
        : unknown > 0
        ? Condition.unknown
        : Condition.healthy;
    final status = critical > 0
        ? context.tr('{0} critical', {'0': critical})
        : warnings > 0
        ? context.tr('{0} warning{1}', {
            '0': warnings,
            '1': warnings > 1 ? 's' : '',
          })
        : unknown > 0
        ? (traces.every((trace) => trace.quality == traces.first.quality)
              ? readingLabel(context, traces.first.latest)
              : context.tr('{0} unavailable', {'0': unknown}))
        : context.tr('Healthy');
    return Panel(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              spacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: metric.color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(metric.icon, size: 18, color: metric.color),
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        context.tr(metric.label),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 17,
                          letterSpacing: -.42,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      context.display.unit(metric),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (MonitoringScope.links(context) case final links?)
                      IconButton(
                        tooltip: historyLabel,
                        icon: Icon(
                          LucideIcons.history,
                          size: 16,
                          semanticLabel: historyLabel,
                        ),
                        onPressed: () => links.history(metric, {
                          if (links.controller.roomIds.isNotEmpty ||
                              links.controller.deviceId != null ||
                              links.controller.sensorId != null)
                            for (final trace in traces) trace.room.id,
                        }),
                      ),
                  ],
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => showLimits(context, traces),
                  child: Tooltip(
                    message: context.tr('{0} thresholds', {
                      '0': context.tr(metric.label),
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Dot(condition, size: 7),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              status,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: condition == Condition.unknown
                                    ? theme.colorScheme.onSurfaceVariant
                                    : condition.ink(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            LucideIcons.gauge,
                            size: 17,
                            color: theme.colorScheme.outline,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 142,
            child: traces.any((t) => t.statistics != null)
                ? TelemetryPlot(
                    traces: traces,
                    highlightedRoom: _highlightRoom,
                    onInspect: (r) => inspectReading(context, r),
                  )
                : Center(
                    child: Text(
                      context.tr('No readings for this period'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, bounds) {
              final available =
                  bounds.maxWidth /
                  (MediaQuery.textScalerOf(context).scale(14) / 14);
              final showStats = available >= 345;
              Widget row(Trace? trace) {
                final reading = trace?.latest;
                final stats = trace?.statistics;
                final state = reading?.condition;
                final isAlert =
                    state == Condition.warning || state == Condition.critical;
                final small = theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                );
                final body = theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 12.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                );
                Widget cell(
                  String header,
                  double? value, {
                  bool primary = false,
                }) {
                  final showQuality =
                      primary &&
                      reading != null &&
                      reading.quality != Quality.received;
                  final text = trace == null
                      ? header
                      : showQuality
                      ? readingLabel(context, reading)
                      : value == null
                      ? '—'
                      : context.display.format(metric, value, units: false);
                  return Expanded(
                    flex: primary ? 18 : 13,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        text,
                        textAlign: TextAlign.right,
                        style: trace == null
                            ? small
                            : primary
                            ? body?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: showQuality ? 11 : 13,
                                color: showQuality
                                    ? theme.colorScheme.outline
                                    : isAlert
                                    ? state!.ink(context)
                                    : theme.colorScheme.onSurface,
                              )
                            : body,
                      ),
                    ),
                  );
                }

                return Container(
                  constraints: BoxConstraints(
                    minHeight: trace == null ? 26 : 32,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 38,
                        child: trace == null
                            ? Text(context.tr('Room'), style: small)
                            : Row(
                                children: [
                                  Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: trace.sensor == null
                                          ? Condition.unknown.color
                                          : traceColor(trace, theme.brightness),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      trace.label,
                                      style: body?.copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      cell(
                        context.tr('Current'),
                        reading?.value,
                        primary: true,
                      ),
                      if (showStats) ...[
                        cell('Min', stats?.min),
                        cell(context.tr('Avg'), stats?.avg),
                        cell('Max', stats?.max),
                      ],
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 13,
                        child: trace == null
                            ? null
                            : Icon(
                                LucideIcons.chevronRight,
                                size: 13,
                                color: theme.colorScheme.outline,
                              ),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  row(null),
                  for (final trace in traces) ...[
                    const Divider(indent: 6, endIndent: 6),
                    Semantics(
                      button: true,
                      label: context.tr('Inspect {0} {1}', {
                        '0': trace.room.name,
                        '1': context.tr(metric.label),
                      }),
                      child: Tooltip(
                        message: trace.sensor == null
                            ? context.tr('Unsupported')
                            : context.tr('{0} · {1} · {2}\nLast received {3}', {
                                '0': trace.sensor!.device.id,
                                '1': trace.sensorId,
                                '2': readingLabel(context, trace.latest),
                                '3': trace.sensor!.lastReading == null
                                    ? '—'
                                    : context.display.clock(
                                        trace.sensor!.lastReading!,
                                        seconds: true,
                                      ),
                              }),
                        child: InkWell(
                          onHover: (active) => _highlight(trace, active),
                          onFocusChange: (active) => _highlight(trace, active),
                          onTap: () => inspectReading(context, trace.latest),
                          borderRadius: BorderRadius.circular(7),
                          child: row(trace),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
