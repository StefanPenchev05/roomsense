import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/environment.dart';
import 'details.dart';
import 'overview_controller.dart';
import 'overview_scope.dart';
import 'widgets/alerts_panel.dart';
import 'widgets/chart.dart';
import 'widgets/common.dart';
import 'widgets/health_panel.dart';
import 'widgets/metric_tiles.dart';
import 'widgets/room_list.dart';

class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key});
  static const title = 'Overview dashboard';

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _roomDetails(Room room) async {
    final showTrends = await showOverviewDetails(context, room: room);
    if (!mounted || !_scroll.hasClients || showTrends != true) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = OverviewScope.of(context);
    final controller = scope.controller;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: theme.brightness == Brightness.dark
          ? colors.surfaceContainerLow
          : const Color(0xFFF6F8FC),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final report = controller.report;
          final room = controller.room;
          return SingleChildScrollView(
            controller: _scroll,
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
                    _Header(controller),
                    const SizedBox(height: 18),
                    if (report == null)
                      _EmptyState(controller)
                    else ...[
                      if (controller.failed ||
                          !report.snapshot.online ||
                          report.outdated) ...[
                        _SyncNotice(controller),
                        const SizedBox(height: 16),
                      ],
                      if (report.rooms.isEmpty)
                        _EmptyState(controller)
                      else ...[
                        if (report.devices.isEmpty) ...[
                          Panel(
                            child: PanelTitle(
                              'No registered devices',
                              trailing: LinkButton(
                                'Devices',
                                () => scope.open(OverviewDestination.devices),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        MetricTiles(controller: controller),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, bounds) {
                            final scale =
                                MediaQuery.textScalerOf(context).scale(14) / 14;
                            final wide = bounds.maxWidth >= 810 * scale;
                            final right = (bounds.maxWidth * .335).clamp(
                              280.0,
                              420.0,
                            );
                            final chart = TrendPanel(
                              controller: controller,
                              trend: report.trend(
                                controller.metric,
                                controller.period,
                                room: room,
                              ),
                              onAnalytics: () =>
                                  scope.open(OverviewDestination.analytics),
                            );
                            final health = SizedBox(
                              height: 304 + (scale - 1).clamp(0, 3) * 190,
                              child: HealthPanel(
                                report: report,
                                room: room,
                                onRooms: () =>
                                    scope.open(OverviewDestination.rooms),
                                onDevices: () => showOverviewDetails(
                                  context,
                                  devices: true,
                                  room: room,
                                ),
                                onHealth: () => showOverviewDetails(context),
                              ),
                            );
                            final table = RoomList(
                              report: report,
                              selected: room,
                              onRoom: _roomDetails,
                              onManage: () =>
                                  scope.open(OverviewDestination.rooms),
                            );
                            final alerts = AlertsPanel(
                              alerts: report.alertsFor(room),
                              now: report.now,
                              onOpen: () =>
                                  scope.open(OverviewDestination.alerts),
                              onIncident: (alert) => _roomDetails(alert.room),
                            );
                            const gap = SizedBox(height: 16);
                            if (wide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      children: [chart, gap, table],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: right,
                                    child: Column(
                                      children: [health, gap, alerts],
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                chart,
                                gap,
                                if (bounds.maxWidth >= 570 * scale)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: health),
                                      const SizedBox(width: 14),
                                      Expanded(child: alerts),
                                    ],
                                  )
                                else ...[
                                  health,
                                  gap,
                                  alerts,
                                ],
                                gap,
                                table,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: LinkButton(
                            'Live monitoring',
                            () => scope.open(OverviewDestination.monitoring),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.controller);
  final OverviewController controller;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = controller.report;
    final room = controller.room;
    final offline =
        report != null && (!report.snapshot.online || controller.failed);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 10,
      spacing: 10,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Semantics(
              header: true,
              child: Text('Overview', style: theme.textTheme.headlineMedium),
            ),
            if (report != null && report.rooms.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: 'Filter by room',
                borderRadius: BorderRadius.circular(9),
                initialValue: room?.id ?? '',
                onSelected: (id) => controller.selectRoom(
                  report.rooms.where((r) => r.id == id).firstOrNull,
                ),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: '', child: Text('All rooms')),
                  for (final item in report.rooms)
                    PopupMenuItem(
                      value: item.id,
                      child: Row(
                        children: [
                          Dot(report.status(item)),
                          const SizedBox(width: 10),
                          Text(item.name),
                        ],
                      ),
                    ),
                ],
                child: Ink(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.building2,
                          size: 15,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            room?.name ?? 'All rooms',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          LucideIcons.chevronDown,
                          size: 14,
                          color: theme.colorScheme.outline,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (report != null)
              Flexible(
                child: TextButton.icon(
                  onPressed: () => showOverviewDetails(context),
                  icon: Icon(
                    offline ? LucideIcons.cloudOff : LucideIcons.cloudCheck,
                    size: 17,
                    color: offline
                        ? Condition.critical.color
                        : Condition.healthy.ink(context),
                  ),
                  label: Text(
                    'Last sync ${clock(report.snapshot.syncedAt, seconds: true)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 6),
            IconButton.outlined(
              tooltip: 'Refresh overview',
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                minimumSize: const Size(36, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: controller.loading ? null : controller.refresh,
              icon: controller.loading
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.refreshCw, size: 16),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.controller);
  final OverviewController controller;
  @override
  Widget build(BuildContext context) {
    final failed = controller.failed;
    final waiting = controller.report == null && !failed;
    return Panel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 52),
        child: Column(
          children: [
            Icon(
              failed
                  ? LucideIcons.cloudOff
                  : waiting
                  ? LucideIcons.refreshCw
                  : LucideIcons.building2,
              size: 34,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              failed
                  ? 'Couldn’t load the overview'
                  : waiting
                  ? 'Syncing measurements…'
                  : 'No rooms registered',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (!waiting)
              if (failed)
                TextButton(
                  onPressed: controller.refresh,
                  child: const Text('Retry'),
                )
              else
                LinkButton(
                  'Manage rooms',
                  () =>
                      OverviewScope.of(context).open(OverviewDestination.rooms),
                ),
          ],
        ),
      ),
    );
  }
}

class _SyncNotice extends StatelessWidget {
  const _SyncNotice(this.controller);
  final OverviewController controller;

  @override
  Widget build(BuildContext context) {
    final report = controller.report!;
    final snapshot = report.snapshot;
    final title = controller.failed
        ? 'Refresh failed'
        : !snapshot.piOnline
        ? 'Raspberry Pi offline'
        : !snapshot.backendOnline
        ? 'Backend disconnected'
        : 'Outdated readings';
    return Semantics(
      liveRegion: true,
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            Icon(
              LucideIcons.triangleAlert,
              color: Condition.warning.ink(context),
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$title. Showing the last snapshot from ${timestamp(snapshot.syncedAt)}.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            TextButton(
              onPressed: controller.refresh,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
