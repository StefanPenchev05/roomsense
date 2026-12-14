import 'package:roomsense/features/users/presentation/access_scope.dart';

import 'dart:math' as math;

import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/overview_report.dart';

class HealthPanel extends StatelessWidget {
  const HealthPanel({
    super.key,
    required this.report,
    required this.failed,
    required this.room,
    required this.onDevices,
    required this.onHealth,
    required this.onRooms,
  });
  final OverviewReport report;
  final bool failed;
  final Room? room;
  final VoidCallback onDevices;
  final VoidCallback onHealth;
  final VoidCallback onRooms;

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
    final unknown = failed || !report.snapshot.piOnline;
    final counts = {
      for (final state in Condition.values)
        if (state != Condition.unknown || report.count(state) > 0)
          state: report.count(state),
    };
    return Panel(
      padding: const EdgeInsets.fromLTRB(19, 16, 19, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            context.tr('Room health'),
            trailing: IconButton(
              tooltip: context.tr('Open rooms'),
              onPressed: onRooms,
              icon: const Icon(LucideIcons.arrowUpRight, size: 17),
              constraints: const BoxConstraints.tightFor(height: 32, width: 32),
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height:
                94 +
                (MediaQuery.textScalerOf(context).scale(14) / 14 - 1).clamp(
                      0,
                      3,
                    ) *
                    90,
            child: room == null
                ? Row(
                    children: [
                      Expanded(
                        flex: 10,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: CustomPaint(
                              painter: _Ring(counts),
                              child: Center(
                                child: FittedBox(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${report.rooms.length}',
                                        style: theme.textTheme.headlineMedium
                                            ?.copyWith(fontSize: 32),
                                      ),
                                      Text(
                                        context.tr('Rooms'),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 9,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width:
                                128 * MediaQuery.textScalerOf(context).scale(1),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final entry in counts.entries)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 7,
                                    ),
                                    child: Row(
                                      children: [
                                        Dot(entry.key, size: 9),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            context.tr(entry.key.label),
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(fontSize: 13),
                                          ),
                                        ),
                                        Text(
                                          '${entry.value}',
                                          style: theme.textTheme.titleSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(room!.name, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 10),
                        StatusBadge(report.status(room!)),
                        const SizedBox(height: 8),
                        Text(
                          activeAlertCount(
                            context,
                            report.alertsFor(room).length,
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 7),
          _StatusRow(
            icon: LucideIcons.cpu,
            title: context.tr('Devices online'),
            value: failed || !report.snapshot.online
                ? context.tr('Unknown')
                : '$connected / $total',
            state: failed || !report.snapshot.online || total == 0
                ? Condition.unknown
                : connected == total
                ? Condition.healthy
                : Condition.warning,
            onTap: onDevices,
          ),
          if (context.can(Permission.health)) ...[
            _StatusRow(
              icon: LucideIcons.server,
              title: 'Raspberry Pi',
              value: failed
                  ? context.tr('Unknown')
                  : !report.snapshot.piOnline
                  ? context.tr('Offline')
                  : context.tr('Online'),
              state: failed
                  ? Condition.unknown
                  : !report.snapshot.piOnline
                  ? Condition.critical
                  : Condition.healthy,
              onTap: onHealth,
            ),
            _StatusRow(
              icon: LucideIcons.cloud,
              title: context.tr('Backend'),
              value: context.tr(
                failed ? 'Unknown' : report.snapshot.backendStatus,
              ),
              state: unknown
                  ? Condition.unknown
                  : !report.snapshot.backendOnline
                  ? Condition.critical
                  : report.snapshot.apiReady
                  ? Condition.healthy
                  : Condition.warning,
              onTap: onHealth,
            ),
            if (!failed &&
                report.snapshot.faults.any(
                  (f) => f != SystemFault.server && f != SystemFault.backend,
                ))
              _StatusRow(
                icon: LucideIcons.activity,
                title: context.tr('System health'),
                value: context.tr(
                  report.snapshot.online ? 'Degraded' : 'Unavailable',
                ),
                state: report.snapshot.online
                    ? Condition.warning
                    : Condition.critical,
                onTap: onHealth,
              ),
          ],
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.state,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String value;
  final Condition state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 34),
        child: Center(
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: theme.colorScheme.outline),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Dot(state, size: 7),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(value, style: theme.textTheme.labelMedium),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 13,
                      color: theme.colorScheme.outline,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.counts);
  final Map<Condition, int> counts;
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * .11;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final total = counts.values.fold(0, (a, b) => a + b);
    if (total == 0) return;
    final gap = counts.values.contains(total) ? 0.0 : .045;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    var start = -math.pi / 2;
    for (final entry in counts.entries) {
      if (entry.value == 0) continue;
      final sweep = 2 * math.pi * entry.value / total;
      canvas.drawArc(
        rect,
        start + gap / 2,
        sweep - gap,
        false,
        paint..color = entry.key.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => oldDelegate.counts != counts;
}

class HealthSkeleton extends StatelessWidget {
  const HealthSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBar(width: 128, height: 17),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                const SkeletonBar(width: 94, height: 94, radius: 47),
                Container(
                  height: 74,
                  width: 74,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).colorScheme.surface,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            const Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 90),
                  SizedBox(height: 16),
                  SkeletonBar(width: 72),
                  SizedBox(height: 16),
                  SkeletonBar(width: 78),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 28),
        for (var i = 0; i < 3; i++)
          const SizedBox(
            height: 33,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: SkeletonBar(width: 116)),
                SizedBox(width: 12),
                SkeletonBar(width: 62),
              ],
            ),
          ),
      ],
    ),
  );
}
