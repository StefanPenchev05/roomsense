import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../application/overview_report.dart';

import 'package:roomsense/features/rooms/presentation/room_scope.dart';

import 'overview_scope.dart';
import 'widgets/alerts_panel.dart';

Future<bool?> showOverviewDetails(
  BuildContext context, {
  Room? room,
  bool devices = false,
}) {
  final scope = OverviewScope.of(context);
  final controller = scope.controller;
  final rooms = RoomScope.of(context);
  return showDialog<bool>(
    context: context,
    builder: (context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final report = controller.report;
        final selected = report?.rooms
            .where((r) => r.id == room?.id)
            .firstOrNull;
        void open(OverviewDestination target) {
          Navigator.pop(context);
          scope.open(target);
        }

        final title = devices
            ? context.tr('Device connectivity')
            : room?.name ?? context.tr('System connectivity');
        return Dialog(
          constraints: const BoxConstraints(maxWidth: 490, maxHeight: 680),
          insetPadding: const EdgeInsets.all(18),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: theme.textTheme.titleLarge),
                    ),
                    IconButton(
                      tooltip: context.tr('Close details'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (controller.feed.initialLoading)
                          Skeleton(
                            devices
                                ? 'Loading devices…'
                                : 'Syncing measurements…',
                            child: const SkeletonRows(
                              count: 4,
                              icons: true,
                              rowHeight: 56,
                            ),
                          )
                        else if (report == null ||
                            report.snapshot.timestamps.isEmpty ||
                            (room != null && selected == null))
                          Text(context.tr('Details unavailable'))
                        else ...[
                          if (!report.snapshot.online || controller.failed)
                            Text(
                              context.tr('Offline · Last known values'),
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: Condition.warning.ink(context),
                              ),
                            ),
                          Text(
                            context.tr('Last sync · {0}', {
                              '0': context.display.timestamp(
                                report.snapshot.syncedAt,
                              ),
                            }),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          if (selected != null && !devices) ...[
                            StatusBadge(report.status(selected)),
                            const SizedBox(height: 12),
                            if (context.prefs.get(Pref.showCached) ||
                                (report.snapshot.online &&
                                    !controller.failed &&
                                    !report.outdated))
                              for (final metric in Metric.values)
                                _Measurement(metric, selected, report.now),
                            const SizedBox(height: 14),
                            Text(
                              context.tr('Active alerts ({0})', {
                                '0': report.alertsFor(selected).length,
                              }),
                              style: theme.textTheme.titleSmall,
                            ),
                            for (final incident in report.alertsFor(selected))
                              IncidentRow(
                                alert: incident,
                                now: report.now,
                                expanded: true,
                              ),
                            const SizedBox(height: 12),
                          ],
                          if (devices || selected != null) ...[
                            _Devices(report, selected),
                            LinkButton(
                              context.tr('Manage devices'),
                              () => open(OverviewDestination.devices),
                            ),
                          ] else if (context.can(Permission.health)) ...[
                            _Line(
                              'Raspberry Pi',
                              controller.failed
                                  ? context.tr('Unknown')
                                  : report.snapshot.piOnline
                                  ? context.tr('Online')
                                  : context.tr('Offline'),
                            ),
                            _Line(
                              context.tr('Backend'),
                              context.tr(
                                controller.failed
                                    ? 'Unknown'
                                    : report.snapshot.backendStatus,
                              ),
                            ),
                            _Line(
                              context.tr('Sensor sync'),
                              report.outdated ||
                                      !report.snapshot.online ||
                                      controller.failed
                                  ? context.tr('Outdated')
                                  : age(
                                      context,
                                      report.snapshot.syncedAt,
                                      report.now,
                                    ),
                            ),
                            _Line(
                              context.tr('Remote API'),
                              context.tr(
                                controller.failed
                                    ? 'Unknown'
                                    : report.snapshot.remoteAvailable
                                    ? 'Available'
                                    : 'Unavailable',
                              ),
                            ),
                            _Line(
                              context.tr('Auto-refresh'),
                              context.prefs.get(Pref.automatic)
                                  ? context.tr('Every {0} seconds', {
                                      '0': context.prefs.get(Pref.refresh),
                                    })
                                  : context.tr('Manual'),
                            ),
                            const SizedBox(height: 12),
                            LinkButton(
                              context.tr('System health'),
                              () => open(OverviewDestination.health),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                if (selected != null && !devices) ...[
                  const Divider(height: 24),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          rooms.open(selected.id);
                        },
                        child: Text(context.tr('Manage rooms')),
                      ),
                      if (report!.devices.isNotEmpty)
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(context, true);
                            controller.selectRoom(selected);
                          },
                          child: Text(context.tr('Show room trends')),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
}

class _Measurement extends StatelessWidget {
  const _Measurement(this.metric, this.room, this.now);
  final Metric metric;
  final Room room;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final series = room.sensors[metric];
    final status = room.availability(metric, now);
    final value = room.value(metric, now);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(metric.icon, color: metric.color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(metric.label),
                  style: theme.textTheme.titleSmall,
                ),
                if (series != null)
                  Text(
                    '${room.current(metric).map((s) => s.device.id).join(', ')} · ${series.lastReading == null ? context.tr('No data') : age(context, series.lastReading!, now)}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            Text(
              context.display.format(metric, value),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: context.tr(room.evaluate(metric, value).label),
              child: Dot(room.evaluate(metric, value)),
            ),
          ] else
            Text(switch (status) {
              Availability.failed => context.tr('Sensor failure'),
              Availability.unsupported => context.tr('Unsupported'),
              Availability.outdated => context.tr('Outdated'),
              _ => context.tr('Unavailable'),
            }, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _Devices extends StatelessWidget {
  const _Devices(this.report, this.room);
  final OverviewReport report;
  final Room? room;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total =
        room?.devices.length ?? report.snapshot.activeInventory.length;
    final connected =
        room?.onlineAt(report.now) ??
        report.snapshot.activeInventory
            .where((d) => d.linkAt(report.now) == LinkState.online)
            .length;
    final list =
        [
          for (final r in room == null ? report.rooms : [room!])
            for (final device in r.devices) (r.name, device),
          if (room == null)
            for (final device in report.snapshot.unassigned)
              (context.tr('Unassigned'), device),
        ]..sort((a, b) {
          final firstOnline = a.$2.linkAt(report.now) == LinkState.online;
          final secondOnline = b.$2.linkAt(report.now) == LinkState.online;
          if (firstOnline == secondOnline) return a.$2.id.compareTo(b.$2.id);
          return firstOnline ? 1 : -1;
        });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('{0} devices · {1} online · {2} offline', {
            '0': total,
            '1': connected,
            '2': total - connected,
          }),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        for (final (r, device) in list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Icon(
                  device.linkAt(report.now) == LinkState.online
                      ? LucideIcons.wifi
                      : LucideIcons.wifiOff,
                  size: 17,
                  color: device.linkAt(report.now) == LinkState.online
                      ? Condition.healthy.ink(context)
                      : Condition.warning.ink(context),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${device.id} · $r',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  child: Text(
                    device.linkAt(report.now) == LinkState.silent
                        ? context.tr('No response')
                        : device.connected
                        ? context.tr('Connected')
                        : context.tr('Offline · {0}', {
                            '0': age(context, device.lastSeen, report.now),
                          }),
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
