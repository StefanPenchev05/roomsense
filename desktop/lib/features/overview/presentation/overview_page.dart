import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_skeletons.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import 'details.dart';
import 'overview_controller.dart';
import 'overview_scope.dart';
import 'widgets/alerts_panel.dart';
import 'widgets/chart.dart';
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
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? colors.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final report = controller.report;
            final hide =
                !context.prefs.get(Pref.showCached) &&
                report != null &&
                (controller.failed ||
                    !report.snapshot.online ||
                    report.outdated);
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
                      LoadingRegion(
                        loading: controller.feed.initialLoading,
                        label: 'Syncing measurements…',
                        placeholder: Column(
                          children: [
                            const MetricSkeleton(),
                            const SizedBox(height: 16),
                            _OverviewPanels(onRoom: _roomDetails),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (report == null) ...[
                              _EmptyState(controller),
                              if (controller.failed)
                                TextButton(
                                  onPressed: () =>
                                      scope.open(OverviewDestination.alerts),
                                  child: Text(context.tr('View alerts')),
                                ),
                            ] else ...[
                              if (controller.failed ||
                                  !report.snapshot.online ||
                                  report.outdated) ...[
                                _SyncNotice(controller),
                                const SizedBox(height: 16),
                              ],
                              if (report.rooms.isEmpty)
                                _EmptyState(controller)
                              else if (report.snapshot.timestamps.isEmpty &&
                                  report.devices.isNotEmpty)
                                Panel(
                                  child: Text(
                                    context.tr('No recorded measurements'),
                                  ),
                                )
                              else ...[
                                if (!hide && report.devices.isNotEmpty) ...[
                                  MetricTiles(controller: controller),
                                  const SizedBox(height: 16),
                                ],
                                if (hide)
                                  AlertsPanel(
                                    includeSystem: controller.room == null,
                                    alerts: report.alertsFor(controller.room),
                                    now: report.now,
                                    onOpen: () =>
                                        scope.open(OverviewDestination.alerts),
                                    onIncident: (alert) =>
                                        _roomDetails(alert.room),
                                  )
                                else
                                  _OverviewPanels(onRoom: _roomDetails),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: LinkButton(
                                    context.tr('Live monitoring'),
                                    () => scope.open(
                                      OverviewDestination.monitoring,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OverviewPanels extends StatelessWidget {
  const _OverviewPanels({required this.onRoom});
  final ValueChanged<Room> onRoom;

  @override
  Widget build(BuildContext context) {
    final scope = OverviewScope.of(context);
    final controller = scope.controller;
    final report = controller.report;
    final room = controller.room;
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final wide = bounds.maxWidth >= 810 * scale;
        final right = (bounds.maxWidth * .335).clamp(280.0, 420.0);
        final health = report == null
            ? const HealthSkeleton()
            : HealthPanel(
                failed: controller.failed,
                report: report,
                room: room,
                onRooms: () => scope.open(OverviewDestination.rooms),
                onDevices: () =>
                    showOverviewDetails(context, devices: true, room: room),
                onHealth: () => showOverviewDetails(context),
              );
        final table = report == null
            ? const TableSkeleton()
            : RoomList(
                report: report,
                selected: room,
                onRoom: onRoom,
                onManage: () => scope.open(OverviewDestination.rooms),
              );
        if (report != null && report.devices.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PanelTitle(
                      context.tr('No registered devices'),
                      trailing: LinkButton(
                        context.tr('Devices'),
                        () => scope.open(OverviewDestination.devices),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(
                        'Assign a device to a room to start collecting measurements.',
                      ),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: table),
                    const SizedBox(width: 16),
                    SizedBox(width: right, child: health),
                  ],
                )
              else ...[
                health,
                const SizedBox(height: 16),
                table,
              ],
            ],
          );
        }
        final chart = report == null
            ? const ChartSkeleton(height: 182)
            : TrendPanel(
                controller: controller,
                trend: report.trend(
                  controller.metric,
                  controller.period,
                  room: room,
                ),
                onAnalytics: () => scope.open(OverviewDestination.analytics),
              );
        final alerts = report == null
            ? const Panel(
                child: SkeletonRows(count: 3, icons: true, rowHeight: 64),
              )
            : AlertsPanel(
                includeSystem: room == null,
                alerts: report.alertsFor(room),
                now: report.now,
                onOpen: () => scope.open(OverviewDestination.alerts),
                onIncident: (alert) => onRoom(alert.room),
              );
        const gap = SizedBox(height: 16);
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: [chart, gap, table])),
              const SizedBox(width: 16),
              SizedBox(
                width: right,
                child: Column(children: [health, gap, alerts]),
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
                crossAxisAlignment: CrossAxisAlignment.start,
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
              child: Text(
                context.tr('Overview'),
                style: theme.textTheme.headlineMedium,
              ),
            ),
            if (report != null && report.devices.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: context.tr('Filter by room'),
                borderRadius: BorderRadius.circular(9),
                initialValue: room?.id ?? '',
                onSelected: (id) => controller.selectRoom(
                  report.rooms.where((r) => r.id == id).firstOrNull,
                ),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: '',
                    child: Text(context.tr('All rooms')),
                  ),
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
                            room?.name ?? context.tr('All rooms'),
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
            if (controller.feed.initialLoading)
              Flexible(
                child: ExcludeSemantics(
                  child: Text(
                    context.tr('Syncing measurements…'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            if (report != null && report.snapshot.timestamps.isNotEmpty)
              Flexible(
                child: TextButton.icon(
                  onPressed: context.can(Permission.health)
                      ? () => showOverviewDetails(context)
                      : null,
                  icon: Icon(
                    offline ? LucideIcons.cloudOff : LucideIcons.cloudCheck,
                    size: 17,
                    color: offline
                        ? Condition.critical.color
                        : Condition.healthy.ink(context),
                  ),
                  label: Text(
                    context.tr('Last sync {0}', {
                      '0': context.display.clock(
                        report.snapshot.syncedAt,
                        seconds: true,
                      ),
                    }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 6),
            IconButton.outlined(
              tooltip: context.tr('Refresh overview'),
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                minimumSize: const Size(36, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: controller.loading
                  ? null
                  : OverviewScope.of(context).refresh,
              icon:
                  controller.loading &&
                      report != null &&
                      !MediaQuery.disableAnimationsOf(context)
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
    return Panel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 52),
        child: Column(
          children: [
            Icon(
              failed ? LucideIcons.cloudOff : LucideIcons.building2,
              size: 34,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              failed
                  ? context.tr('Couldn’t load the overview')
                  : context.tr('No rooms registered'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (failed)
              TextButton(
                onPressed: controller.loading
                    ? null
                    : OverviewScope.of(context).refresh,
                child: Text(context.tr('Retry')),
              )
            else
              LinkButton(
                context.tr('Manage rooms'),
                () => OverviewScope.of(context).open(OverviewDestination.rooms),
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
        ? context.tr('Refresh failed')
        : snapshot.interruption != null
        ? context.tr(
            context.can(Permission.health)
                ? snapshot.interruption!
                : 'Measurement sync interrupted',
          )
        : context.tr('Outdated readings');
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
                snapshot.timestamps.isEmpty
                    ? title
                    : context.prefs.get(Pref.showCached)
                    ? context.tr('{0}. Showing the last snapshot from {1}.', {
                        '0': title,
                        '1': context.display.timestamp(snapshot.syncedAt),
                      })
                    : context.tr('{0}. Outdated readings hidden.', {
                        '0': title,
                      }),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            TextButton(
              onPressed: controller.loading
                  ? null
                  : OverviewScope.of(context).refresh,
              child: Text(context.tr('Retry')),
            ),
          ],
        ),
      ),
    );
  }
}
