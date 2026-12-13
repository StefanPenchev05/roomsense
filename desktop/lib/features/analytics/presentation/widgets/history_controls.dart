import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../domain/history_range.dart';
import '../analytics_controller.dart';

class ExportButton extends StatefulWidget {
  const ExportButton(this.model, {super.key});
  final AnalyticsController model;
  @override
  State<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<ExportButton> {
  bool saving = false;
  Future<void> _export() async {
    final report = widget.model.report!;
    setState(() => saving = true);
    final rows = context.prefs.get(Pref.csvGaps)
        ? report.slots
        : report.slots - report.missing;
    String message;
    try {
      final path = await widget.model.save(report);
      if (!mounted || path == null) return;
      message = context.tr('Saved {0} rows to {1}', {'0': rows, '1': path});
    } catch (_) {
      if (!mounted) return;
      message = context.tr(
        'Couldn’t save the CSV. Check the destination and try again.',
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.tr(
      'Save raw readings for the selected rooms, metric and dates',
    ),
    child: FilledButton.icon(
      onPressed: saving || (widget.model.report?.slots ?? 0) == 0
          ? null
          : _export,
      icon: const Icon(LucideIcons.download, size: 16),
      label: Text(saving ? context.tr('Saving…') : context.tr('Export CSV')),
      style: FilledButton.styleFrom(
        minimumSize: const Size(40, 38),
        padding: const EdgeInsets.symmetric(horizontal: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );
}

class HistoryControls extends StatelessWidget {
  const HistoryControls(this.model, {super.key});
  final AnalyticsController model;

  Future<void> _custom(BuildContext context) async {
    final times = model.report!.snapshot.timestamps;
    final selected = model.range.days;
    final first = DateUtils.dateOnly(context.display.local(times.first));
    final last = DateUtils.dateOnly(context.display.local(times.last));
    final result = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange:
          selected != null &&
              !selected.$1.isBefore(first) &&
              !selected.$2.isAfter(last)
          ? DateTimeRange(start: selected.$1, end: selected.$2)
          : null,
      currentDate: last,
      helpText: context.tr('Select dates'),
      saveText: context.tr('Apply'),
      builder: (context, child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 610),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: child,
          ),
        ),
      ),
    );
    if (result != null && context.mounted) {
      model.select(range: HistoryRange.calendar(result.start, result.end));
    }
  }

  @override
  Widget build(BuildContext context) {
    final roomNames = {
      for (final room in model.report!.snapshot.historyRooms)
        room.id: room.archived
            ? context.tr('{0} (removed)', {'0': room.name})
            : room.name,
    };
    final rooms = model.roomIds;
    final days = model.range.days;
    String date(DateTime day) =>
        context.display.date(context.display.midnight(day), short: true);
    const periods = {
      Period.hour: 'Last hour',
      Period.sixHours: 'Last 6 hours',
      Period.day: 'Last 24 hours',
      Period.week: 'Last 7 days',
    };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceButton<Metric>(
          label: context.tr(model.metric.label),
          hint: context.tr('Measurement'),
          icon: model.metric.icon,
          choices: {
            for (final metric in Metric.values)
              metric: context.tr(metric.label),
          },
          selected: model.metric,
          onSelect: (metric) => model.select(metric: metric),
        ),
        ChoiceButton<String>(
          label: rooms.isEmpty
              ? context.tr('All rooms')
              : rooms.length == 1
              ? roomNames[rooms.first]!
              : context.tr('{0} rooms', {'0': rooms.length}),
          hint: context.tr('Compare rooms'),
          icon: LucideIcons.doorOpen,
          all: context.tr('All rooms'),
          choices: roomNames,
          multiple: rooms,
          onChange: (selection) => model.select(rooms: selection),
        ),
        ChoiceButton<String>(
          label: days == null
              ? context.tr(periods[model.range.period]!)
              : days.$1 == days.$2
              ? date(days.$1)
              : '${date(days.$1)} – ${date(days.$2)}',
          hint: context.tr('Date range'),
          icon: LucideIcons.calendarDays,
          choices: {
            for (final e in periods.entries) e.key.name: context.tr(e.value),
            'custom': context.tr('Custom dates…'),
          },
          selected: model.range.period?.name ?? 'custom',
          onSelect: (key) {
            if (key == 'custom') {
              _custom(context);
            } else {
              model.select(
                range: HistoryRange.rolling(Period.values.byName(key!)),
              );
            }
          },
        ),
        if (rooms.isNotEmpty ||
            model.metric != Metric.temperature ||
            model.range.period != Period.day ||
            model.resolution != Resolution.halfHour)
          IconButton(
            tooltip: context.tr('Reset filters'),
            onPressed: model.reset,
            icon: const Icon(LucideIcons.rotateCcw, size: 16),
          ),
      ],
    );
  }
}
