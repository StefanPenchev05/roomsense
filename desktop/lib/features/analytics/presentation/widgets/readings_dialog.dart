import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/domain/trace.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../application/history_report.dart';

Future<void> showReadings(
  BuildContext context,
  HistoryReport report, {
  Room? room,
  DateTime? time,
  Reading? bucket,
}) => showDialog<void>(
  context: context,
  builder: (_) =>
      _ReadingsDialog(report: report, room: room, time: time, bucket: bucket),
);

class _ReadingsDialog extends StatefulWidget {
  const _ReadingsDialog({
    required this.report,
    this.room,
    this.time,
    this.bucket,
  });
  final HistoryReport report;
  final Room? room;
  final DateTime? time;
  final Reading? bucket;
  @override
  State<_ReadingsDialog> createState() => _ReadingsDialogState();
}

class _ReadingsDialogState extends State<_ReadingsDialog> {
  Condition? filter;
  static const pageSize = 9;
  late final all =
      (widget.bucket == null
              ? widget.report.readings
              : widget.report.bucketReadings(widget.bucket!))
          .where(
            (reading) =>
                widget.room == null || reading.trace.room.id == widget.room!.id,
          )
          .toList()
          .reversed
          .toList();
  late List<Reading> rows = all;
  late int page = widget.time == null
      ? 0
      : all.indexWhere((r) => r.time == widget.time) ~/ pageSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metric = widget.report.metric;
    final start = page * pageSize;
    final end = (start + pageSize).clamp(0, rows.length);
    final locale = MaterialLocalizations.of(context);
    String number(int n) => locale.formatDecimal(n);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 790, maxHeight: 710),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('{0} readings', {
                        '0': context.tr(metric.label),
                      }),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: context.tr('Close readings'),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    widget.bucket == null
                        ? widget.room?.name ?? context.tr('Selected rooms')
                        : context.tr('{0} · Interval ending {1}', {
                            '0': widget.room!.name,
                            '1': context.display.timestamp(widget.bucket!.time),
                          }),
                    style: theme.textTheme.titleSmall,
                  ),
                  ChoiceButton<Condition>(
                    label: filter == Condition.unknown
                        ? context.tr('Missing')
                        : filter == null
                        ? context.tr('All conditions')
                        : context.tr(filter!.label),
                    hint: context.tr('Filter by condition'),
                    icon: LucideIcons.listFilter,
                    choices: {
                      for (final item in Condition.values)
                        item: item == Condition.unknown
                            ? context.tr('Missing')
                            : context.tr(item.label),
                    },
                    selected: filter,
                    all: context.tr('All conditions'),
                    onSelect: (value) => setState(() {
                      filter = value;
                      page = 0;
                      rows = value == null
                          ? all
                          : all.where((r) => r.condition == value).toList();
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(),
              Flexible(
                child: SingleChildScrollView(
                  key: ValueKey((page, filter)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            context.tr('No matching readings'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      for (final reading in rows.sublist(start, end))
                        ColoredBox(
                          color: reading.time == widget.time
                              ? theme.colorScheme.primaryContainer
                              : Colors.transparent,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 12,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SizedBox(
                                  width: 210,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        reading.trace.room.name,
                                        style: theme.textTheme.titleSmall,
                                      ),
                                      Text(
                                        context.display.timestamp(reading.time),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 152,
                                  child: Text(
                                    '${reading.trace.sensor!.device.id} · ${reading.trace.sensorId}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                                SizedBox(
                                  width: 90,
                                  child: Text(
                                    reading.value == null
                                        ? context.tr('Missing')
                                        : context.display.format(
                                            metric,
                                            reading.value!,
                                          ),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                SizedBox(
                                  width: MediaQuery.textScalerOf(context)
                                      .scale(126),
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: StatusBadge(reading.condition),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    rows.isEmpty
                        ? context.tr('0 readings')
                        : context.tr('{0}–{1} of {2}', {
                            '0': number(start + 1),
                            '1': number(end),
                            '2': number(rows.length),
                          }),
                    style: theme.textTheme.bodySmall,
                  ),
                  Wrap(
                    children: [
                      IconButton(
                        tooltip: context.tr('Newest readings'),
                        onPressed: page == 0
                            ? null
                            : () => setState(() => page = 0),
                        icon: const Icon(LucideIcons.chevronsLeft),
                      ),
                      IconButton(
                        tooltip: context.tr('Newer readings'),
                        onPressed: page == 0
                            ? null
                            : () => setState(() => page--),
                        icon: const Icon(LucideIcons.chevronLeft),
                      ),
                      IconButton(
                        tooltip: context.tr('Older readings'),
                        onPressed: end == rows.length
                            ? null
                            : () => setState(() => page++),
                        icon: const Icon(LucideIcons.chevronRight),
                      ),
                      IconButton(
                        tooltip: context.tr('Oldest readings'),
                        onPressed: end == rows.length
                            ? null
                            : () => setState(
                                () => page = (rows.length - 1) ~/ pageSize,
                              ),
                        icon: const Icon(LucideIcons.chevronsRight),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
