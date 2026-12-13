import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_plot.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/history_report.dart';
import 'readings_dialog.dart';

class ComparisonTable extends StatelessWidget {
  const ComparisonTable(this.report, {super.key});
  final HistoryReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metric = report.metric;
    final hasPrevious = report.previousMeans.isNotEmpty;
    final style = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 13,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final locale = MaterialLocalizations.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            context.tr('Room comparison'),
            trailing: LinkButton(
              context.tr('View readings'),
              () => showReadings(context, report),
            ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, bounds) {
              final width =
                  bounds.maxWidth /
                  (MediaQuery.textScalerOf(context).scale(14) / 14);
              final compact = width < 610;
              Widget row(Trace? trace) {
                final stats = trace?.statistics;
                final prior = report.previousMeans[trace?.room.id];
                final diff = stats == null || prior == null
                    ? null
                    : stats.avg - prior;
                final textStyle = trace == null
                    ? theme.textTheme.bodySmall
                    : style;
                Widget cell(
                  String label,
                  String? value, {
                  int flex = 10,
                  bool bold = false,
                }) => Expanded(
                  flex: flex,
                  child: Text(
                    trace == null ? label : value ?? '—',
                    textAlign: TextAlign.right,
                    style: bold && trace != null
                        ? textStyle?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          )
                        : textStyle,
                  ),
                );
                String? formatted(double? value) => value == null
                    ? null
                    : context.display.format(metric, value);
                return InkWell(
                  onTap: trace == null
                      ? null
                      : () => showReadings(context, report, room: trace.room),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: trace == null ? 8 : 11,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: compact ? 19 : 21,
                          child: Row(
                            children: [
                              if (trace != null) ...[
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: traceColor(trace, theme.brightness),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  trace?.room.name ?? context.tr('Room'),
                                  style: trace == null
                                      ? textStyle
                                      : style?.copyWith(
                                          color: theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!compact) cell('Min', formatted(stats?.min)),
                        cell(
                          context.tr('Average'),
                          formatted(stats?.avg),
                          bold: true,
                          flex: 11,
                        ),
                        if (!compact) cell('Max', formatted(stats?.max)),
                        if (hasPrevious && width > 450)
                          cell(
                            context.tr('Change'),
                            diff == null
                                ? null
                                : context.display.format(
                                    metric,
                                    diff,
                                    difference: true,
                                    signed: true,
                                    fallback: 1,
                                  ),
                            flex: 13,
                          ),
                        if (width > 380)
                          cell(
                            context.tr('Readings'),
                            locale.formatDecimal(stats?.count ?? 0),
                            flex: 11,
                          ),
                        Expanded(
                          flex: compact ? 11 : 20,
                          child: trace == null
                              ? Text(
                                  context.tr('In range'),
                                  textAlign: TextAlign.right,
                                  style: textStyle,
                                )
                              : _Distribution(stats, showBar: !compact),
                        ),
                        const SizedBox(width: 8),
                        if (trace == null)
                          const SizedBox(width: 15)
                        else
                          Icon(
                            LucideIcons.chevronRight,
                            size: 15,
                            color: theme.colorScheme.outline,
                          ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  row(null),
                  for (final trace in report.traces) ...[
                    const Divider(),
                    row(trace),
                  ],
                  const Divider(),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      for (final (condition, count) in [
                        (
                          Condition.healthy,
                          (report.statistics?.count ?? 0) -
                              (report.statistics?.violations ?? 0),
                        ),
                        (Condition.warning, report.statistics?.warnings ?? 0),
                        (Condition.critical, report.statistics?.critical ?? 0),
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Dot(condition, size: 7),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '${locale.formatDecimal(count)} ${context.tr(condition.label).toLowerCase()}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      if (hasPrevious && width > 450)
                        Text(
                          context.tr(
                            'Change from the preceding period’s average.',
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Distribution extends StatelessWidget {
  const _Distribution(this.stats, {required this.showBar});
  final MeasurementStats? stats;
  final bool showBar;
  @override
  Widget build(BuildContext context) {
    final s = stats;
    if (s == null) return const Text('—', textAlign: TextAlign.right);
    return Tooltip(
      message: context.tr('{0} warning · {1} critical', {
        '0': s.warnings,
        '1': s.critical,
      }),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (showBar)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 14, right: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Row(
                    children: [
                      for (final (n, state) in [
                        (s.count - s.violations, Condition.healthy),
                        (s.warnings, Condition.warning),
                        (s.critical, Condition.critical),
                      ])
                        if (n > 0)
                          Expanded(
                            flex: n,
                            child: Container(height: 6, color: state.color),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          Flexible(
            child: Text(
              context.display.percent(s.healthyPercent),
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}
