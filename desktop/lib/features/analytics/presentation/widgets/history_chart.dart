import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_plot.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../application/history_report.dart';
import '../../domain/history_range.dart';
import '../analytics_controller.dart';
import 'readings_dialog.dart';

class HistoryChart extends StatefulWidget {
  const HistoryChart(this.report, this.model, {super.key});
  final HistoryReport report;
  final AnalyticsController model;
  @override
  State<HistoryChart> createState() => _HistoryChartState();
}

class _HistoryChartState extends State<HistoryChart> {
  String? highlight;
  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final resolution = widget.model.resolution;
    final metric = report.metric;
    final stats = report.statistics;
    final theme = Theme.of(context);

    String date(DateTime time) =>
        '${context.display.date(time)} · ${context.display.clock(time)}';
    final available = Resolution.values.where(
      (r) =>
          r == Resolution.samples ||
          r.interval * 2 <= report.times.last.difference(report.times.first),
    );
    final selected = available.contains(resolution)
        ? resolution
        : Resolution.samples;
    final traces = report.plot(selected);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('{0} trends', {'0': context.tr(metric.label)}),
                    style: theme.textTheme.titleLarge?.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${date(report.times.first)}  –  ${date(report.times.last)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              ChoiceButton<Resolution>(
                label: context.tr(selected.label),
                hint: context.tr('Chart interval'),
                icon: LucideIcons.chartSpline,
                selected: selected,
                choices: {
                  for (final item in available) item: context.tr(item.label),
                },
                onSelect: (item) => widget.model.setResolution(item!),
              ),
            ],
          ),
          if (stats != null) ...[
            const SizedBox(height: 18),
            _Summary(report, stats),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: TelemetryPlot(
                historical: true,
                traces: traces,
                highlightedRoom: highlight,
                onInspect: (reading) => showReadings(
                  context,
                  report,
                  room: reading.trace.room,
                  time: selected == Resolution.samples ? reading.time : null,
                  bucket: selected == Resolution.samples ? null : reading,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final trace in traces)
                  MouseRegion(
                    onEnter: (_) => setState(() => highlight = trace.room.id),
                    onExit: (_) => setState(() => highlight = null),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () =>
                          showReadings(context, report, room: trace.room),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: traceColor(trace, theme.brightness),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                trace.room.name,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ] else
            Padding(
              padding: const EdgeInsets.all(26),
              child: Center(
                child: Text(context.tr('No readings for this period')),
              ),
            ),
          if (report.unsupported.isNotEmpty || report.missing > 0) ...[
            const SizedBox(height: 10),
            Text(
              [
                if (report.missing > 0)
                  context.tr('{0} missing readings excluded from statistics', {
                    '0': report.missing,
                  }),
                if (report.unsupported.isNotEmpty)
                  context.tr('No {0} sensor in {1}', {
                    '0': context.tr(metric.label).toLowerCase(),
                    '1': report.unsupported.map((r) => r.name).join(', '),
                  }),
              ].join('  ·  '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.report, this.stats);
  final HistoryReport report;
  final MeasurementStats stats;
  @override
  Widget build(BuildContext context) {
    final metric = report.metric;
    final theme = Theme.of(context);
    final values = [
      (context.tr('Average'), context.display.format(metric, stats.avg)),
      ('Minimum', context.display.format(metric, stats.min)),
      ('Maximum', context.display.format(metric, stats.max)),
      (
        context.tr('Std. deviation'),
        context.display.format(
          metric,
          stats.deviation,
          difference: true,
          fallback: 2,
        ),
      ),
      (context.tr('In range'), context.display.percent(stats.healthyPercent)),
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        final cols =
            (bounds.maxWidth /
                    (112 * MediaQuery.textScalerOf(context).scale(14) / 14))
                .floor()
                .clamp(1, values.length);
        return Wrap(
          runSpacing: 12,
          children: [
            for (final (label, value) in values)
              SizedBox(
                width: bounds.maxWidth / cols,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 21,
                        letterSpacing: -.55,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
