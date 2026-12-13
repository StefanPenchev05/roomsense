import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../application/overview_report.dart';
import 'overview_scope.dart';
import 'widgets/alerts_panel.dart';

Future<bool?> showOverviewDetails(
  BuildContext context, {
  Room? room,
  bool devices = false,
}) {
  final scope = OverviewScope.of(context);
  final controller = scope.controller;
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
            ? 'Device connectivity'
            : room?.name ?? 'System connectivity';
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
                      tooltip: 'Close details',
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
                        if (report == null ||
                            (room != null && selected == null))
                          const Text('Details unavailable')
                        else ...[
                          if (!report.snapshot.online || controller.failed)
                            Text(
                              'Offline · Last known values',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: Condition.warning.ink(context),
                              ),
                            ),
                          Text(
                            'Last sync · ${context.display.timestamp(report.snapshot.syncedAt)}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          if (selected != null && !devices) ...[
                            StatusBadge(report.status(selected)),
                            const SizedBox(height: 12),
                            if (context.prefs.get(Pref.showCached) || (report.snapshot.online && !controller.failed && !report.outdated)) for (final metric in Metric.values)
                              _Measurement(metric, selected, report.now),
                            const SizedBox(height: 14),
                            Text(
                              'Active alerts (${report.alertsFor(selected).length})',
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
                              'Manage devices',
                              () => open(OverviewDestination.devices),
                            ),
                          ] else ...[
                            _Line(
                              'Raspberry Pi',
                              report.snapshot.piOnline ? 'Online' : 'Offline',
                            ),
                            _Line(
                              'Backend',
                              report.snapshot.backendOnline
                                  ? 'Connected'
                                  : 'Disconnected',
                            ),
                            _Line(
                              'Sensor sync',
                              report.outdated
                                  ? 'Outdated'
                                  : age(report.snapshot.syncedAt, report.now),
                            ),
                            _Line('API', context.prefs.get(Pref.address)),
                            _Line('Auto-refresh', context.prefs.get(Pref.automatic) ? 'Every ${context.prefs.get(Pref.refresh)} seconds' : 'Manual'),
                            const SizedBox(height: 12),
                            LinkButton(
                              'System health',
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
                        onPressed: () => open(OverviewDestination.rooms),
                        child: const Text('Manage rooms'),
                      ),
                      if (report!.devices.isNotEmpty)
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(context, true);
                            controller.selectRoom(selected);
                          },
                          child: const Text('Show room trends'),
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
    final value = status == Availability.current ? series!.values.last : null;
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
                Text(metric.label, style: theme.textTheme.titleSmall),
                if (series != null)
                  Text(
                    '${series.device.id} · ${series.lastReading == null ? 'No data' : age(series.lastReading!, now)}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            Text(context.display.format(metric,value), style: theme.textTheme.titleSmall),
            const SizedBox(width: 8),
            Tooltip(
              message: metric.evaluate(value).label,
              child: Dot(metric.evaluate(value)),
            ),
          ] else
            Text(switch (status) {
              Availability.failed => 'Sensor failure',
              Availability.unsupported => 'Unsupported',
              Availability.outdated => 'Outdated',
              _ => 'Unavailable',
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
    final total = room?.devices.length ?? report.devices.length;
    final connected = room?.connected ?? report.connected;
    final list =
        [
          for (final r in room == null ? report.rooms : [room!])
            for (final device in r.devices) (r, device),
        ]..sort(
          (a, b) => a.$2.connected == b.$2.connected
              ? a.$2.id.compareTo(b.$2.id)
              : a.$2.connected
              ? 1
              : -1,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$total devices · $connected online · ${total - connected} offline',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        for (final (r, device) in list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Icon(
                  device.connected ? LucideIcons.wifi : LucideIcons.wifiOff,
                  size: 17,
                  color: device.connected
                      ? Condition.healthy.ink(context)
                      : Condition.warning.ink(context),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${device.id} · ${r.name}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  child: Text(
                    device.connected
                        ? 'Connected'
                        : 'Offline · ${age(device.lastSeen, report.now)}',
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
