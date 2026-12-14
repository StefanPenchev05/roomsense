import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/alert_filter.dart';
import 'alert_controller.dart';
import 'alert_scope.dart';

class AlertFilters extends StatelessWidget {
  const AlertFilters(
    this.query,
    this.changed, {
    super.key,
    required this.history,
  });
  final AlertFilter query;
  final VoidCallback changed;
  final bool history;

  Future<void> _time(BuildContext context, bool start) async {
    final format = context.display;
    final initial = format.local(
      (start ? query.from : query.until) ?? DateTime.now(),
    );
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1970),
      lastDate: DateTime(2200),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !context.mounted) return;
    final instant = format.timeOn(day, time.hour, time.minute);
    if (start) {
      query.from = instant;
    } else {
      query.until = instant
          .add(const Duration(minutes: 1))
          .subtract(const Duration(microseconds: 1));
    }
    changed();
  }

  @override
  Widget build(BuildContext context) {
    final model = AlertScope.of(context).model;
    final entries = model.records.map((r) => r.origin);
    Widget pick<T extends Object>(
      String title,
      IconData icon,
      Map<T, String> values,
      T? selected,
      ValueChanged<T?> update,
    ) {
      final label = context.tr(title);
      return ChoiceButton<T>(
        hint: label,
        icon: icon,
        label: values[selected] ?? label,
        selected: selected,
        all: context.tr('All'),
        choices: values,
        onSelect: (v) {
          update(v);
          changed();
        },
      );
    }

    Widget time(bool start) {
      final date = start ? query.from : query.until;
      final label = context.tr(start ? 'From' : 'Until');
      return OutlinedButton.icon(
        onPressed: () => _time(context, start),
        icon: const Icon(LucideIcons.calendarDays, size: 16),
        label: Text(
          date == null
              ? label
              : '$label · ${context.display.date(date)} ${context.display.clock(date)}',
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        pick(
          'Severity',
          LucideIcons.signal,
          {for (final s in Severity.values) s: context.tr(s.label)},
          query.severity,
          (v) => query.severity = v,
        ),
        pick(
          'Category',
          LucideIcons.layers,
          {
            for (final s in AlertCategory.values)
              if (s != AlertCategory.infrastructure || model.technical)
                s: context.tr(s.label),
          },
          query.category,
          (v) => query.category = v,
        ),
        if (history)
          pick(
            'Status',
            LucideIcons.activity,
            {true: context.tr('Active'), false: context.tr('Resolved')},
            query.active,
            (v) => query.active = v,
          ),
        pick(
          'Acknowledgement',
          LucideIcons.checkCheck,
          {
            true: context.tr('Acknowledged'),
            false: context.tr('Unacknowledged'),
          },
          query.acknowledged,
          (v) => query.acknowledged = v,
        ),
        pick(
          'Room',
          LucideIcons.doorOpen,
          {
            for (final f in entries)
              if (f.roomId != null) f.roomId!: f.roomName!,
            for (final r in model.feed.snapshot?.rooms ?? <Room>[])
              r.id: r.name,
          },
          query.room,
          (v) => query.room = v,
        ),
        pick(
          'Device',
          LucideIcons.cpu,
          {
            for (final f in entries)
              if (f.deviceId != null) f.deviceId!: f.deviceId!,
            for (final d in model.feed.snapshot?.inventory ?? <Device>[])
              d.id: d.id,
          },
          query.device,
          (v) => query.device = v,
        ),
        pick(
          'Sensor',
          LucideIcons.radio,
          {
            for (final f in entries)
              if (f.sensor != null) f.sensor!: f.sensor!,
            if (query.sensor != null) query.sensor!: query.sensor!,
          },
          query.sensor,
          (v) => query.sensor = v,
        ),
        pick(
          'Measurement',
          LucideIcons.gauge,
          {for (final m in Metric.values) m: context.tr(m.label)},
          query.metric,
          (v) => query.metric = v,
        ),
        time(true),
        time(false),
        if (query.from != null &&
            query.until != null &&
            query.from!.isAfter(query.until!))
          Text(
            context.tr('End time must follow start time.'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
