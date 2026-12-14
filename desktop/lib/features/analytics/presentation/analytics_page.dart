import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_skeletons.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import 'analytics_controller.dart';
import 'widgets/history_controls.dart';
import 'widgets/history_chart.dart';
import 'widgets/comparison_table.dart';

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});
  static const title = 'Historical data and analytics';

  @override
  Widget build(BuildContext context) {
    final model = AnalyticsScope.of(context);
    final theme = Theme.of(context);
    final report = model.report;
    final snapshot = model.feed.snapshot;
    final failed = model.feed.failed;
    final cached =
        snapshot != null &&
        snapshot.timestamps.isNotEmpty &&
        (!snapshot.online ||
            failed ||
            model.feed.observedAt.difference(snapshot.syncedAt) >= staleAfter);
    final hasDevices =
        snapshot?.historyRooms.any(
          (room) => room.devices.isNotEmpty || room.history.isNotEmpty,
        ) ??
        false;
    const gap = SizedBox(height: 16);
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width > 1050 ? 28 : 16,
            vertical: 22,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr('Historical data'),
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (!model.feed.automatic)
                            IconButton(
                              tooltip: context.tr('Refresh readings'),
                              onPressed: model.feed.loading
                                  ? null
                                  : model.refresh,
                              icon: Icon(
                                LucideIcons.refreshCw,
                                size: 18,
                                semanticLabel: context.tr('Refresh readings'),
                              ),
                            ),
                          if (snapshot != null &&
                              snapshot.timestamps.isNotEmpty)
                            IconButton(
                              tooltip: context.tr('Alert history'),
                              icon: Icon(
                                LucideIcons.bell,
                                size: 18,
                                semanticLabel: context.tr('Alert history'),
                              ),
                              onPressed: () {
                                final window = model.range.resolve(
                                  snapshot.syncedAt,
                                  context.display,
                                );
                                AlertScope.of(context).open(
                                  AlertRequest(
                                    tab: AlertTab.history,
                                    room: model.roomIds.singleOrNull,
                                    metric: model.metric,
                                    from: window.start,
                                    until: window.end,
                                  ),
                                );
                              },
                            ),
                          if (snapshot != null &&
                              snapshot.rooms.any(
                                (r) =>
                                    model.roomIds.isEmpty ||
                                    model.roomIds.contains(r.id),
                              ))
                            if (MonitoringScope.links(context)
                                case final links?)
                              IconButton(
                                tooltip: context.tr('Live readings'),
                                onPressed: links.live,
                                icon: Icon(
                                  LucideIcons.activity,
                                  size: 18,
                                  semanticLabel: context.tr('Live readings'),
                                ),
                              ),
                          if (model.canExport) ExportButton(model),
                        ],
                      ),
                    ],
                  ),
                  gap,
                  LoadingRegion(
                    loading: model.feed.initialLoading,
                    label: 'Loading measurements…',
                    placeholder: const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilterSkeleton(widths: [146, 128, 150]),
                        gap,
                        ChartSkeleton(
                          height: 220,
                          summary: _HistorySummarySkeleton(),
                        ),
                        gap,
                        TableSkeleton(),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (snapshot == null || report == null)
                          _Message(
                            context.tr('Couldn’t load history'),
                            action: model.refresh,
                          )
                        else ...[
                          if (cached) ...[
                            if (context.can(Permission.health) &&
                                snapshot.interruption != null &&
                                snapshot.piOnline &&
                                snapshot.backendOnline)
                              Text(
                                context.tr(snapshot.interruption!),
                                style: theme.textTheme.titleSmall,
                              ),
                            _Message(
                              context.tr(
                                'Showing saved history through {0}. Connection interrupted.',
                                {
                                  '0': context.display.timestamp(
                                    snapshot.syncedAt,
                                  ),
                                },
                              ),
                              action: model.feed.loading ? null : model.refresh,
                            ),
                            gap,
                          ],
                          if (!hasDevices || snapshot.timestamps.isEmpty)
                            _Message(
                              snapshot.historyRooms.isEmpty
                                  ? context.tr('No rooms registered')
                                  : !hasDevices
                                  ? context.tr('No registered devices')
                                  : context.tr('No recorded measurements'),
                            )
                          else ...[
                            HistoryControls(model),
                            gap,
                            if (report.slots == 0)
                              _Message(
                                report.times.isEmpty
                                    ? context.tr(
                                        'No measurements in this date range',
                                      )
                                    : context.tr(
                                        'No {0} sensor in the selected rooms',
                                        {
                                          '0': context
                                              .tr(model.metric.label)
                                              .toLowerCase(),
                                        },
                                      ),
                                action: model.reset,
                                button: context.tr('Reset filters'),
                              )
                            else ...[
                              HistoryChart(report, model),
                              gap,
                              ComparisonTable(report),
                            ],
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistorySummarySkeleton extends StatelessWidget {
  const _HistorySummarySkeleton();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = (bounds.maxWidth / (112 * scale)).floor().clamp(1, 5);
      return Wrap(
        runSpacing: 12,
        children: [
          for (var i = 0; i < 5; i++)
            SizedBox(
              width: bounds.maxWidth / columns,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 72, height: 11),
                  SizedBox(height: 10),
                  SkeletonBar(width: 62, height: 22),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Message extends StatelessWidget {
  const _Message(this.message, {this.action, this.button = 'Retry'});
  final String message;
  final VoidCallback? action;
  final String button;
  @override
  Widget build(BuildContext context) => Panel(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.info,
              size: 18,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        if (action != null)
          TextButton(onPressed: action, child: Text(context.tr(button))),
      ],
    ),
  );
}
