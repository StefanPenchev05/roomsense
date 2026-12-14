import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/teaching_profile.dart';
import 'profile_draft.dart';

class ClassroomFields extends StatefulWidget {
  const ClassroomFields(
    this.draft, {
    super.key,
    required this.locations,
    required this.changed,
    required this.number,
    required this.clock,
    this.request = false,
  });
  final ProfileDraft draft;
  final bool request;
  final Set<String> locations;
  final VoidCallback changed;
  final Widget Function(Target target) number;
  final DateTime Function() clock;
  @override
  State<ClassroomFields> createState() => _ClassroomFieldsState();
}

class _ClassroomFieldsState extends State<ClassroomFields> {
  ProfileDraft get draft => widget.draft;
  late final location = TextEditingController(text: draft.locations);
  String? error;
  bool locationFull = false;
  @override
  void dispose() {
    location.dispose();
    super.dispose();
  }

  Future<void> _schedule() async {
    final display = draft.display;
    final now = display.local(widget.clock());
    final start = draft.startsAt;
    final initial = start == null || !start.isAfter(now)
        ? display.midnight(now, offset: 1).add(const Duration(hours: 9))
        : display.local(start);
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: DateTime(9999, 12, 31),
      currentDate: now,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final date = display.timeOn(day, time.hour, time.minute);
    if (date.hour != time.hour ||
        date.minute != time.minute ||
        date.day != day.day ||
        !date.isAfter(widget.clock())) {
      setState(
        () => error = 'Choose a future time that exists in this time zone.',
      );
      return;
    }
    error = null;
    draft.startsAt = date.toUtc();
    widget.changed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final display = draft.display;
    final start = draft.startsAt;
    final zone = context.prefs.get(Pref.zone);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 9),
      child: Text(context.tr(text), style: theme.textTheme.titleSmall),
    );
    Widget equipment(bool mandatory) {
      final selection = mandatory ? draft.requiredFacilities : draft.preferred;
      final other = mandatory ? draft.preferred : draft.requiredFacilities;
      return Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final facility in Facility.values)
            FilterChip(
              key: ValueKey(
                '${mandatory ? "required" : "preferred"}-${facility.name}',
              ),
              selected: selection.contains(facility),
              label: Text(context.tr(facility.label)),
              onSelected: (on) {
                if (on) {
                  other.remove(facility);
                  selection.add(facility);
                } else {
                  selection.remove(facility);
                }
                widget.changed();
              },
            ),
        ],
      );
    }

    final duration = draft.parsed[Target.duration];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('Attendance and availability'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 14,
          children: [
            for (final t in [Target.students, Target.capacity, Target.duration])
              SizedBox(width: 228, child: widget.number(t)),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.request)
          Text(
            context.tr(
              'Only confirmed periods are ranked. Changes apply to this request only.',
            ),
          )
        else
          SwitchListTile.adaptive(
            key: const ValueKey('confirmed-availability'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              context.tr('Require confirmed availability'),
              style: theme.textTheme.titleSmall,
            ),
            subtitle: Text(
              context.tr(
                'Exclude rooms with unknown availability for the full session.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            value: draft.requireAvailability,
            onChanged: (v) {
              draft.requireAvailability = v;
              widget.changed();
            },
          ),
        label('Teaching date and time'),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('schedule'),
              onPressed: _schedule,
              icon: const Icon(LucideIcons.calendar, size: 16),
              label: Text(
                start == null
                    ? context.tr('Choose date and time')
                    : '${display.date(start)} · ${display.clock(start)}',
              ),
            ),
            if (start != null && !widget.request)
              TextButton(
                onPressed: () {
                  draft.startsAt = null;
                  draft.setup = 0;
                  error = null;
                  widget.changed();
                },
                child: Text(context.tr('Clear time')),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (start == null)
          Text(
            context.tr(
              widget.request
                  ? 'Select a future period including setup time.'
                  : 'Leave the time open for a reusable profile.',
            ),
            style: theme.textTheme.bodySmall,
          )
        else ...[
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(context.tr('Setup time'), style: theme.textTheme.bodyMedium),
              ChoiceButton<int>(
                label: context.tr('{0} min', {'0': draft.setup}),
                hint: context.tr('Setup time'),
                icon: LucideIcons.timer,
                selected: draft.setup,
                choices: {
                  for (final v in [0, 15, 30])
                    v: context.tr('{0} min', {'0': v}),
                },
                onSelect: (v) {
                  draft.setup = v!;
                  widget.changed();
                },
              ),
            ],
          ),
          if (duration != null)
            Builder(
              builder: (context) {
                final from = start.subtract(Duration(minutes: draft.setup));
                final end = start.add(Duration(minutes: duration.toInt()));
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.tr('Room needed from {0} to {1} · {2}', {
                      '0': '${display.date(from)} ${display.clock(from)}',
                      '1': '${display.date(end)} ${display.clock(end)}',
                      '2': zone == 'system'
                          ? context.tr('System time zone')
                          : zone,
                    }),
                    style: theme.textTheme.bodyMedium,
                  ),
                );
              },
            ),
        ],
        if (error != null || start != null && !start.isAfter(widget.clock()))
          Text(
            context.tr(
              error ?? 'This teaching time has passed. Choose a new date before reuse.',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        const SizedBox(height: 18),
        const Divider(),
        label('Required equipment'),
        Text(
          context.tr('The classroom must have these facilities.'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        equipment(true),
        label('Accessibility requirements'),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final a in Accessibility.values)
              FilterChip(
                label: Text(context.tr(a.label)),
                selected: draft.accessibility.contains(a),
                onSelected: (on) {
                  on
                      ? draft.accessibility.add(a)
                      : draft.accessibility.remove(a);
                  widget.changed();
                },
              ),
          ],
        ),
        const SizedBox(height: 18),
        const Divider(),
        label('Preferred equipment'),
        Text(
          context.tr(
            'Optional. Selecting an item here moves it out of the required list.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        equipment(false),
        const SizedBox(height: 20),
        TextField(
          key: const ValueKey('teaching-locations'),
          controller: location,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: context.tr('Preferred locations'),
            errorText: locationFull
                ? context.tr('Use up to 200 characters.')
                : null,
            helperText: context.tr(
              'Optional. Separate buildings or locations with commas.',
            ),
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) {
            locationFull = false;
            draft.locations = v;
            widget.changed();
          },
        ),
        if (widget.locations.isNotEmpty) ...[
          label('Locations from Rooms'),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final v in widget.locations)
                ActionChip(
                  label: Text(v),
                  onPressed: () {
                    final parts = location.text
                        .split(',')
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toSet();
                    if (!parts.add(v)) parts.remove(v);
                    final text = parts.join(', ');
                    if (text.length > 200) {
                      setState(() => locationFull = true);
                      return;
                    }
                    locationFull = false;
                    location.text = draft.locations = text;
                    widget.changed();
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}
