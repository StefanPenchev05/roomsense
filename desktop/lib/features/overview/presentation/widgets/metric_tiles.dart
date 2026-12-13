import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/overview_report.dart';
import '../overview_controller.dart';
import 'chart.dart';

class MetricTiles extends StatelessWidget {
  const MetricTiles({super.key, required this.controller});
  final OverviewController controller;

  @override
  Widget build(BuildContext context) => MetricGrid(
    tile: (metric) => _MetricTile(
      trend: controller.report!.trend(
        metric,
        Period.sixHours,
        room: controller.room,
      ),
      selected: metric == controller.metric,
      room: controller.room,
      onSelect: () => controller.selectMetric(metric),
    ),
  );
}

class MetricGrid extends StatelessWidget {
  const MetricGrid({super.key, required this.tile});
  final Widget Function(Metric metric) tile;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final width = bounds.maxWidth;
      final columns = width >= 735 * scale
          ? 4
          : width >= 354 * scale
          ? 2
          : 1;
      final gap = width >= 840 ? 16.0 : 10.0;
      final tileWidth = (width - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final metric in Metric.values)
            SizedBox(width: tileWidth, child: tile(metric)),
        ],
      );
    },
  );
}

class MetricSkeleton extends StatelessWidget {
  const MetricSkeleton({super.key});

  @override
  Widget build(BuildContext context) => MetricGrid(
    tile: (_) => const Panel(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonBar(width: 29, height: 29, radius: 9),
              SizedBox(width: 9),
              Flexible(child: SkeletonBar(width: 90)),
            ],
          ),
          SizedBox(height: 14),
          SkeletonBar(width: 88, height: 29),
          SizedBox(height: 14),
          SkeletonBar(width: 106, height: 10),
        ],
      ),
    ),
  );
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.trend,
    required this.selected,
    required this.room,
    required this.onSelect,
  });
  final Trend trend;
  final bool selected;
  final Room? room;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metric = trend.metric;
    final value = trend.current;
    final delta = trend.delta;
    final change = delta == null
        ? null
        : context.display.roundedDelta(metric, delta);
    final condition = value == null
        ? Condition.unknown
        : metric.evaluate(value, room?.bands(metric));
    final hint = room == null && value != null
        ? context.tr('Average across {0} reporting rooms', {
            '0': trend.contributors,
          })
        : value == null
        ? context.tr(trend.availability.name)
        : context.tr(condition.label);
    return Tooltip(
      message: context.tr('{0} · Show {1} trend', {
        '0': hint,
        '1': context.tr(metric.label).toLowerCase(),
      }),
      child: Panel(
        selected: selected,
        onTap: onSelect,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: metric.color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(metric.icon, size: 17, color: metric.color),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    context.tr(metric.label),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                if (room != null) Dot(condition),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Flexible(
                  flex: 6,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(
                          text: value == null
                              ? '—'
                              : context.display.format(
                                  metric,
                                  value,
                                  units: false,
                                ),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 28,
                            height: 1.18,
                          ),
                          children: [
                            if (value != null)
                              TextSpan(
                                text: ' ${context.display.unit(metric)}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 35,
                    child: CustomPaint(painter: SparkPainter(trend)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (change == null)
              Text(switch (trend.availability) {
                Availability.current => context.tr('No comparison'),
                Availability.failed => context.tr('Sensor failure'),
                Availability.outdated => context.tr('Outdated'),
                Availability.unavailable => context.tr('Unavailable'),
                Availability.unsupported => context.tr('Unsupported'),
              }, style: theme.textTheme.bodySmall)
            else
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Icon(
                    change < 0
                        ? LucideIcons.arrowDownRight
                        : change > 0
                        ? LucideIcons.arrowUpRight
                        : LucideIcons.minus,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  Text(
                    context.display.format(
                      metric,
                      delta!.abs(),
                      difference: true,
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    context.tr('vs 6h ago'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
