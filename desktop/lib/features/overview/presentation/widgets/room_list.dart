import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/overview_report.dart';

class RoomList extends StatelessWidget {
  const RoomList({
    super.key,
    required this.report,
    required this.onRoom,
    required this.onManage,
    required this.selected,
  });
  final OverviewReport report;
  final ValueChanged<Room> onRoom;
  final VoidCallback onManage;
  final Room? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Panel(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: PanelTitle(
              context.tr('All rooms'),
              trailing: LinkButton(context.tr('Manage rooms'), onManage),
            ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, bounds) {
              final width =
                  bounds.maxWidth /
                  (MediaQuery.textScalerOf(context).scale(14) / 14);
              final metrics = [
                if (width > 380) Metric.temperature,
                if (width > 550) Metric.humidity,
                if (width > 450) Metric.co2,
                if (width > 740) Metric.noise,
              ];
              final devices = width > 490;
              Widget row(Room? room) {
                Widget cell(
                  String text,
                  int flex, {
                  bool muted = false,
                  String? hint,
                }) {
                  final child = Text(
                    text,
                    style: room == null || muted
                        ? theme.textTheme.bodySmall
                        : theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                  return Expanded(
                    flex: flex,
                    child: hint == null
                        ? child
                        : Tooltip(message: hint, child: child),
                  );
                }

                final alerts = room == null ? 0 : report.alertsFor(room).length;
                return Container(
                  color: room == null
                      ? theme.colorScheme.surfaceContainerLow
                      : null,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  constraints: BoxConstraints(
                    minHeight: room == null ? 33 : 51,
                  ),
                  child: Row(
                    children: [
                      if (room == null)
                        cell(context.tr('Room'), 18)
                      else
                        Expanded(
                          flex: 18,
                          child: Row(
                            children: [
                              if (width > 390) ...[
                                Icon(
                                  const [
                                    LucideIcons.presentation,
                                    LucideIcons.monitor,
                                    LucideIcons.flaskConical,
                                    LucideIcons.armchair,
                                    LucideIcons.bookOpen,
                                    LucideIcons.sofa,
                                  ][report.rooms.indexOf(room) % 6],
                                  size: 16,
                                  color: theme.colorScheme.outline,
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: Text(
                                  room.name,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontSize: 13,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                          ),
                        ),
                      if (room == null)
                        cell(context.tr('Status'), 14)
                      else
                        Expanded(
                          flex: 14,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Tooltip(
                                message: activeAlertCount(context, alerts),
                                child: StatusBadge(report.status(room)),
                              ),
                            ),
                          ),
                        ),
                      for (final metric in metrics)
                        if (room == null)
                          cell(
                            metric == Metric.temperature
                                ? 'Temp.'
                                : context.tr(metric.label),
                            10,
                          )
                        else if (room.availability(metric, report.now) ==
                            Availability.current)
                          cell(
                            context.display.format(
                              metric,
                              room.value(metric, report.now)!,
                              units: metric != Metric.co2,
                            ),
                            10,
                          )
                        else
                          cell(
                            '—',
                            10,
                            muted: true,
                            hint:
                                '${context.tr(metric.label)} ${context.tr(room.availability(metric, report.now).name)}',
                          ),
                      if (devices)
                        cell(
                          room == null
                              ? context.tr('Devices')
                              : '${room.onlineAt(report.now)}/${room.devices.length}',
                          8,
                          hint: context.tr('Online / assigned'),
                        ),
                      if (width > 650)
                        cell(
                          room == null ? context.tr('Alerts') : '$alerts',
                          7,
                        ),
                      SizedBox(
                        width: 14,
                        child: room == null
                            ? null
                            : Icon(
                                LucideIcons.chevronRight,
                                size: 14,
                                color: theme.colorScheme.outline,
                              ),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  row(null),
                  for (final room in report.rooms) ...[
                    if (room != report.rooms.first)
                      const Divider(indent: 18, endIndent: 18),
                    Semantics(
                      button: true,
                      label: context.tr('View {0}', {'0': room.name}),
                      child: Ink(
                        color: selected == room
                            ? theme.colorScheme.primaryContainer.withValues(
                                alpha: .5,
                              )
                            : null,
                        child: InkWell(
                          onTap: () => onRoom(room),
                          child: row(room),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
