import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../room_scope.dart';
import 'room_common.dart';

Future<void> compareRooms(
  BuildContext context,
  OverviewReport report,
  bool hide,
  List<Room> initial,
) async {
  var ids = initial.map((r) => r.id).toSet();
  final selected = await showDialog<Set<String>>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          final rooms = report.rooms
              .where((r) => ids.isEmpty || ids.contains(r.id))
              .toList();
          final theme = Theme.of(context);
          Widget cell(String text, {bool bold = false}) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
            child: Text(
              text,
              style: bold
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.bodyMedium,
            ),
          );
          return Dialog(
            insetPadding: const EdgeInsets.all(20),
            constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 680),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        context.tr('Room comparison'),
                        style: theme.textTheme.titleLarge,
                      ),
                      ChoiceButton<String>(
                        label: context.tr('{0} rooms', {'0': rooms.length}),
                        hint: context.tr('Filter rooms'),
                        icon: LucideIcons.listFilter,
                        all: context.tr('All rooms'),
                        choices: {
                          for (final room in report.rooms) room.id: room.name,
                        },
                        multiple: ids,
                        onChange: (v) => setState(() => ids = v),
                      ),
                    ],
                  ),
                  roomGap,
                  Flexible(
                    child: SingleChildScrollView(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Table(
                          defaultVerticalAlignment:
                              TableCellVerticalAlignment.middle,
                          defaultColumnWidth: const FixedColumnWidth(150),
                          border: TableBorder(
                            horizontalInside: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          children: [
                            TableRow(
                              children: [
                                cell(context.tr('Room')),
                                ...rooms.map((r) => cell(r.name, bold: true)),
                              ],
                            ),
                            TableRow(
                              children: [
                                cell(context.tr('Status')),
                                for (final room in rooms)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: StatusBadge(report.status(room)),
                                    ),
                                  ),
                              ],
                            ),
                            for (final m in Metric.values)
                              TableRow(
                                children: [
                                  cell(context.tr(m.label)),
                                  for (final r in rooms)
                                    cell(
                                      metricText(
                                        context,
                                        report,
                                        r,
                                        m,
                                        hidden: hide,
                                      ),
                                      bold: true,
                                    ),
                                ],
                              ),
                            TableRow(
                              children: [
                                cell(context.tr('Devices')),
                                for (final r in rooms)
                                  cell(deviceStatus(context, r, report.now)),
                              ],
                            ),
                            TableRow(
                              children: [
                                cell(context.tr('Active alerts')),
                                for (final r in rooms)
                                  cell('${report.alertsFor(r).length}'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  roomGap,
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(context.tr('Close')),
                      ),
                      FilledButton.icon(
                        onPressed: rooms.length < 2
                            ? null
                            : () => Navigator.pop(
                                context,
                                rooms.map((r) => r.id).toSet(),
                              ),
                        icon: const Icon(LucideIcons.chartSpline, size: 17),
                        label: Text(context.tr('Compare history')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  if (selected != null && context.mounted) {
    RoomScope.of(context).history(selected);
  }
}
