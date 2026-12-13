import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../../domain/room_directory.dart';

extension RoomIcon on RoomKind {
  IconData get icon => switch (this) {
    RoomKind.meeting => LucideIcons.presentation,
    RoomKind.office => LucideIcons.monitor,
    RoomKind.lab => LucideIcons.flaskConical,
    RoomKind.studio => LucideIcons.palette,
    RoomKind.library => LucideIcons.bookOpen,
    RoomKind.lounge => LucideIcons.sofa,
    RoomKind.classroom => LucideIcons.graduationCap,
    RoomKind.other => LucideIcons.doorOpen,
  };
}

class RoomIdentity extends StatelessWidget {
  const RoomIdentity(this.room, this.info, {super.key, this.large = false});
  final Room room;
  final RoomInfo? info;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = info?.kind ?? RoomKind.other;
    final color = [
      theme.colorScheme.primary,
      const Color(0xff0aa994),
      const Color(0xff9066df),
      const Color(0xffdd8635),
    ][kind.index % 4];
    final subtitle = [
      context.tr(kind.label),
      if (info?.code.isNotEmpty == true) info!.code,
      if (info?.location.isNotEmpty == true) info!.location,
    ].join(' · ');
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(large ? 14 : 11),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            kind.icon,
            size: large ? 26 : 21,
            color: theme.brightness == Brightness.dark
                ? Color.lerp(color, Colors.white, .28)
                : color,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                room.name,
                style: large
                    ? theme.textTheme.headlineMedium
                    : theme.textTheme.titleMedium,
                maxLines: large ? null : 2,
                overflow: large ? null : TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Tooltip(
                message: subtitle,
                child: Text(
                  subtitle,
                  style: theme.textTheme.bodySmall,
                  maxLines: large ? null : 1,
                  overflow: large ? null : TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String metricText(
  BuildContext context,
  OverviewReport report,
  Room room,
  Metric metric, {
  bool hidden = false,
}) {
  final state = room.availability(metric, report.now);
  if (state == Availability.unsupported) return context.tr('Unsupported');
  if (hidden) return context.tr('Unavailable');
  if (state == Availability.current) {
    return context.display.format(metric, room.value(metric, report.now)!);
  }
  return context.tr(switch (state) {
    Availability.outdated => 'Outdated',
    Availability.failed => 'Sensor failure',
    _ => 'Missing',
  });
}

String deviceStatus(BuildContext context, Room room) => room.devices.isEmpty
    ? context.tr('No devices')
    : context.tr('{0}/{1} online', {
        '0': room.connected,
        '1': room.devices.length,
      });

class DeviceInfo extends StatelessWidget {
  const DeviceInfo(this.device, {super.key, this.owner});
  final Device device;
  final String? owner;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supported = device.metrics
        .map((m) => context.tr(m.label))
        .join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(
              '${device.id} · ${context.tr(device.name)}',
              style: theme.textTheme.titleSmall,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Dot(
                  device.connected ? Condition.healthy : Condition.warning,
                  size: 7,
                ),
                const SizedBox(width: 5),
                Text(
                  context.tr(device.connected ? 'Online' : 'Offline'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (owner != null)
          Text(
            owner!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        Text(
          supported.isEmpty ? context.tr('No sensor channels') : supported,
          style: theme.textTheme.bodySmall,
        ),
        Text(
          context.tr('Last contact · {0}', {
            '0': context.display.timestamp(device.lastSeen),
          }),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

const roomGap = SizedBox(height: 16);

class RoomGrid extends StatelessWidget {
  const RoomGrid(
    this.children, {
    super.key,
    this.minimum = 335,
    this.maxColumns = 3,
  });
  final List<Widget> children;
  final double minimum;
  final int maxColumns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final cols = ((bounds.maxWidth + 16) / (minimum * scale + 16))
          .floor()
          .clamp(1, maxColumns);
      final width = (bounds.maxWidth - 16 * (cols - 1)) / cols;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
