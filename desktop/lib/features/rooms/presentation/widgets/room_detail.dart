import 'package:roomsense/features/devices/presentation/device_info.dart';
import 'package:roomsense/features/devices/presentation/device_details.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_detail.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/overview/presentation/widgets/chart.dart'
    show SparkPainter;

import '../../application/room_history.dart';
import '../../domain/room_directory.dart';
import '../room_scope.dart';
import 'room_common.dart';
import 'threshold_fields.dart';

class RoomDetail extends StatelessWidget {
  const RoomDetail({
    super.key,
    required this.room,
    required this.info,
    required this.report,
    required this.hide,
    required this.edit,
    required this.remove,
  });
  final Room room;
  final RoomInfo? info;
  final OverviewReport report;
  final bool hide;
  final ValueChanged<int>? edit;
  final VoidCallback? remove;

  @override
  Widget build(BuildContext context) {
    final scope = RoomScope.of(context);
    final centre = AlertScope.of(context);
    Widget openAlerts(AlertTab tab) => LinkButton(
      context.tr('View all'),
      () => centre.open(AlertRequest(tab: tab, room: room.id)),
    );
    final theme = Theme.of(context);
    final last = room.lastMeasurement;
    final alerts = report.alertsFor(room);
    final history = pastAlerts(report.snapshot, room);
    final assigned = room.devices;
    Widget card(String title, List<Widget> children, {Widget? action}) => Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(context.tr(title), trailing: action),
          roomGap,
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const Divider(height: 24),
            child,
          ],
        ],
      ),
    );
    Widget link(String title, int index) => TextButton(
      onPressed:
          edit == null ||
              !context.can(
                index == 1 ? Permission.assign : Permission.thresholds,
              )
          ? null
          : () => edit!(index),
      child: Text(context.tr(title)),
    );
    Widget item(String title, String subtitle, Condition state) => Row(
      children: [
        Dot(state),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => scope.open(null),
              icon: const Icon(LucideIcons.arrowLeft, size: 17),
              label: Text(context.tr('All rooms')),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () => scope.live(room.id),
                  icon: const Icon(LucideIcons.activity, size: 16),
                  label: Text(context.tr('Live monitoring')),
                ),
                OutlinedButton.icon(
                  onPressed: () => scope.history({room.id}),
                  icon: const Icon(LucideIcons.chartSpline, size: 16),
                  label: Text(context.tr('Analytics')),
                ),
                FilledButton.icon(
                  onPressed: edit == null ? null : () => edit!(0),
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  label: Text(context.tr('Edit room')),
                ),
                IconButton(
                  onPressed: remove,
                  tooltip: context.tr('Remove room'),
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 17,
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
        ),
        roomGap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: RoomIdentity(room, info, large: true)),
                  const SizedBox(width: 10),
                  StatusBadge(report.status(room)),
                ],
              ),
              if (scope.service?.directory.classrooms[room.id]
                  case final inventory?) ...[
                roomGap,
                Text(
                  [
                    context.tr('Simulated classroom'),
                    if (inventory.seats != null)
                      context.tr('{0} seats', {'0': inventory.seats!}),
                    for (final f in inventory.facilities ?? const <Never>{})
                      context.tr(f.label),
                    for (final a in inventory.access ?? const <Never>{})
                      context.tr(a.label),
                  ].join(' · '),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              if (info?.description.isNotEmpty == true) ...[
                roomGap,
                Text(info!.description, style: theme.textTheme.bodyMedium),
              ],
              roomGap,
              Wrap(
                spacing: 20,
                runSpacing: 6,
                children: [
                  Text(room.id, style: theme.textTheme.bodySmall),
                  Text(
                    deviceStatus(context, room, report.now),
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    context.tr('Last measurement · {0}', {
                      '0': last == null
                          ? context.tr('Never')
                          : context.display.timestamp(last),
                    }),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        PanelTitle(
          context.tr('Environmental conditions'),
          trailing: Text(
            context.tr('Last hour'),
            style: theme.textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 12),
        if (assigned.isEmpty)
          Panel(child: Text(context.tr('No devices assigned')))
        else
          RoomGrid(
            [for (final m in Metric.values) _Metric(m, room, report, hide)],
            minimum: 247,
            maxColumns: 4,
          ),
        roomGap,
        RoomGrid(
          [
            Column(
              children: [
                card('Assigned devices', [
                  if (assigned.isEmpty)
                    Text(
                      context.tr('No devices assigned'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  for (final device in assigned)
                    InkWell(
                      onTap: () => showDevice(context, centre, device.id),
                      child: DeviceInfo(device, report.now),
                    ),
                ], action: link('Manage assignments', 1)),
                roomGap,
                card('Thresholds', [
                  for (final m in Metric.values) _Limits(m, room),
                ], action: link('Edit thresholds', 2)),
              ],
            ),
            Column(
              children: [
                card('Active alerts', [
                  if (alerts.isEmpty)
                    Text(
                      context.tr('No active alerts'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  for (final alert in alerts)
                    InkWell(
                      onTap: alert.recordId == null
                          ? null
                          : () => showAlert(context, centre, alert.recordId!),
                      child: item(
                        context.tr(alert.description),
                        '${alert.device.id} · ${context.display.timestamp(alert.since)}',
                        alert.severity,
                      ),
                    ),
                ], action: openAlerts(AlertTab.active)),
                roomGap,
                card('Alert history', [
                  if (history.isEmpty)
                    Text(
                      context.tr(
                        'No past threshold alerts in the last seven days.',
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  for (final alert in history.take(6))
                    item(
                      '${context.tr(alert.metric.label)} · ${context.tr(alert.severity.label)}',
                      '${alert.device} · ${context.display.timestamp(alert.from)} – ${context.display.timestamp(alert.until)}',
                      alert.severity,
                    ),
                  if (history.length > 6)
                    ExpansionTile(
                      key: const PageStorageKey('room_detail-expanded'),
                      title: Text(
                        context.tr('Earlier alerts ({0})', {
                          '0': history.length - 6,
                        }),
                      ),
                      tilePadding: EdgeInsets.zero,
                      children: [
                        for (final alert in history.skip(6))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: item(
                              '${context.tr(alert.metric.label)} · ${context.tr(alert.severity.label)}',
                              '${alert.device} · ${context.display.timestamp(alert.from)} – ${context.display.timestamp(alert.until)}',
                              alert.severity,
                            ),
                          ),
                      ],
                    ),
                ], action: openAlerts(AlertTab.history)),
              ],
            ),
          ],
          minimum: 398,
          maxColumns: 2,
        ),
      ],
    );
  }
}

class _Limits extends StatelessWidget {
  const _Limits(this.metric, this.room);
  final Metric metric;
  final Room room;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bands = room.bands(metric);
    final (lc, lw, hw, hc) = bands;
    String number(double value) => context.display.format(metric, value);
    String limits(double a, double b) => metric.twoSided
        ? '< ${number(a)}  /  ≥ ${number(b)}'
        : '≥ ${number(b)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Text(context.tr(metric.label), style: theme.textTheme.titleSmall),
            Text(
              context.tr(bands == metric.bands ? 'Default' : 'Custom'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            for (final e in [
              (Condition.healthy, rangeText(context, metric, bands)),
              (Condition.warning, limits(lw, hw)),
              (Condition.critical, limits(lc, hc)),
            ])
              Tooltip(
                message: context.tr(e.$1.label),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Dot(e.$1, size: 6),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(e.$2, style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.metric, this.room, this.report, this.hide);
  final Metric metric;
  final Room room;
  final OverviewReport report;
  final bool hide;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trend = report.trend(metric, Period.hour, room: room);
    final current = trend.current;
    final channels = room.current(metric);
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(metric.icon, size: 18, color: metric.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(metric.label),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (current != null && !hide)
                StatusBadge(room.evaluate(metric, current)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            metricText(context, report, room, metric, hidden: hide),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('Target · {0}', {
              '0': rangeText(context, metric, room.bands(metric)),
            }),
            style: theme.textTheme.bodySmall,
          ),
          SizedBox(
            height: 52,
            child: trend.hasData
                ? CustomPaint(painter: SparkPainter(trend))
                : Center(child: Text('—', style: theme.textTheme.bodySmall)),
          ),
          if (trend.hasData)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in [
                  ('Min', trend.minimum),
                  ('Avg', trend.average),
                  ('Max', trend.maximum),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr(e.$1), style: theme.textTheme.bodySmall),
                      Text(
                        context.display.format(metric, e.$2),
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
              ],
            )
          else
            Text(
              context.tr('No recorded measurements'),
              style: theme.textTheme.bodyMedium,
            ),
          if (channels.length > 1 && !hide) ...[
            const Divider(height: 18),
            Text(
              context.tr('Average of reporting sensors'),
              style: theme.textTheme.bodySmall,
            ),
            for (final sensor in channels)
              if (sensor.availability(report.now) == Availability.current)
                Text(
                  '${sensor.device.id} · ${context.display.format(metric, sensor.values.last!)} · ${context.tr(room.evaluate(metric, sensor.values.last!).label)}',
                  style: theme.textTheme.bodySmall,
                )
              else
                Text(
                  '${sensor.device.id} · ${context.tr(sensor.availability(report.now).name)}',
                  style: theme.textTheme.bodySmall,
                ),
          ],
        ],
      ),
    );
  }
}
