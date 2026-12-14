import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'health_controller.dart';
import 'health_widgets.dart';

import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';

import 'health_overview.dart';
import 'services.dart';
import 'performance.dart';
import 'event_log.dart';
import 'diagnostics.dart';

class SystemHealthPage extends StatelessWidget {
  const SystemHealthPage({super.key});
  static const title = 'System health';
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final overview = OverviewScope.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final feed = model.feed;
    final log = model.log;
    final latest = log.report;
    final warning = log.stale || feed.snapshot?.interruption != null;
    final reason = feed.failed
        ? feed.timedOut
              ? 'Connection timed out'
              : 'Data sync failed'
        : feed.snapshot?.interruption ?? 'Health data unavailable';
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? colors.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: SingleChildScrollView(
          controller: model.scroll,
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.widthOf(context) > 1050 ? 28 : 16,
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
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          context.tr(title),
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton.outlined(
                            tooltip: context.tr(
                              feed.loading
                                  ? 'Checking services…'
                                  : 'Refresh health',
                            ),
                            onPressed: feed.loading
                                ? null
                                : () => feed.refresh(),
                            icon:
                                feed.loading &&
                                    !model.pending &&
                                    !MediaQuery.disableAnimationsOf(context) &&
                                    !MediaQuery.highContrastOf(context)
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(LucideIcons.refreshCw, size: 16),
                          ),
                          FilledButton.icon(
                            onPressed: feed.loading ? null : model.diagnose,
                            icon: const Icon(LucideIcons.stethoscope, size: 17),
                            label: Text(context.tr('Run diagnostics')),
                          ),
                        ],
                      ),
                    ],
                  ),
                  gap,
                  Panel(
                    padding: const EdgeInsets.all(6),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final t in HealthTab.values)
                          Semantics(
                            selected: t == model.tab,
                            child: TextButton.icon(
                              key: ValueKey(t),
                              onPressed: () => model.select(t),
                              style: TextButton.styleFrom(
                                backgroundColor: model.tab == t
                                    ? colors.primaryContainer
                                    : Colors.transparent,
                                foregroundColor: t == model.tab
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: Icon(
                                const [
                                  LucideIcons.layoutDashboard,
                                  LucideIcons.server,
                                  LucideIcons.chartLine,
                                  LucideIcons.listFilter,
                                  LucideIcons.stethoscope,
                                ][t.index],
                                size: 16,
                              ),
                              label: Text(context.tr(t.label)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  gap,
                  if (warning && !model.pending) ...[
                    Panel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.triangleAlert,
                            size: 18,
                            color: colors.error,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                [
                                  context.tr(reason),
                                  if (log.stale && latest != null)
                                    context.tr('Last known values from {0}', {
                                      '0': stamp(context, latest.point.time),
                                    })
                                  else if (!log.stale)
                                    context.tr('Measurement sync interrupted'),
                                ].join(' · '),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: feed.loading ? null : overview.refresh,
                            child: Text(context.tr('Retry')),
                          ),
                        ],
                      ),
                    ),
                    gap,
                  ],
                  LoadingRegion(
                    loading: model.pending,
                    label: 'Loading system health…',
                    placeholder: const Column(
                      children: [
                        Panel(child: SkeletonRows(count: 2, icons: true)),
                        gap,
                        HealthGrid([
                          _resourceSkeleton,
                          _resourceSkeleton,
                          _resourceSkeleton,
                          _resourceSkeleton,
                        ]),
                        gap,
                        Panel(child: SkeletonRows(count: 7, icons: true)),
                      ],
                    ),
                    child: switch (model.tab) {
                      HealthTab.overview => const HealthOverview(),
                      HealthTab.services => const Services(),
                      HealthTab.performance => const Performance(),
                      HealthTab.events => const EventLog(),
                      HealthTab.diagnostics => const DiagnosticResults(),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _resourceSkeleton = Panel(child: SkeletonRows(count: 2));
}
