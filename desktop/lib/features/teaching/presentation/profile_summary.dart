import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/priorities.dart';
import '../domain/teaching_profile.dart';
import 'priority_view.dart';

class ProfileSummary extends StatelessWidget {
  const ProfileSummary(
    this.profile, {
    super.key,
    required this.now,
    required this.edit,
  });
  final TeachingProfile profile;
  final DateTime now;
  final ValueChanged<int> edit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final display = context.display;
    final targets = profile.targets;
    String measure(Metric m, Target t) =>
        display.format(m, targets[t]!.toDouble());
    final ranges = {
      Metric.temperature:
          '${measure(Metric.temperature, Target.cool)} – ${measure(Metric.temperature, Target.warm)}',
      Metric.humidity:
          '${measure(Metric.humidity, Target.dry)} – ${measure(Metric.humidity, Target.humid)}',
      Metric.co2: '≤ ${measure(Metric.co2, Target.carbon)}',
      Metric.noise: '≤ ${measure(Metric.noise, Target.sound)}',
    };
    Widget panel(String title, int index, List<Widget> children) => Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            context.tr(title),
            trailing: TextButton(
              onPressed: () => edit(index),
              child: Text(
                context.tr(switch (index) {
                  2 => 'Compare criteria',
                  1 => 'Edit classroom',
                  _ => 'Edit targets',
                }),
                semanticsLabel: '${context.tr('Edit')} · ${context.tr(title)}',
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
    Widget line(IconData icon, String name, String value, {Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: color ?? theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr(name),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: theme.textTheme.titleSmall,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        );
    final comfort = panel('Comfort targets', 0, [
      for (final m in Metric.values)
        line(m.icon, m.label, ranges[m]!, color: m.color),
      const Divider(),
      line(
        LucideIcons.slidersHorizontal,
        'Flexibility',
        context.tr(profile.flexibility.label),
      ),
      Text(
        context.tr(
          'Personal targets never change safety rules or room thresholds.',
        ),
        style: theme.textTheme.bodySmall,
      ),
    ]);
    final start = profile.startsAt;
    String teachingTime(DateTime start) {
      final end = profile.endsAt!;
      final nextDay = display.date(start) != display.date(end);
      final finish = nextDay
          ? '${display.date(end)} · ${display.clock(end)}'
          : display.clock(end);
      return '${display.date(start)} · ${display.clock(start)} – $finish';
    }

    String list(Iterable<String> values) => values.isEmpty
        ? context.tr('None')
        : values.map((v) => context.tr(v)).join(', ');
    final schedule = Column(
      children: [
        line(
          LucideIcons.users,
          'Students',
          targets[Target.students].toString(),
        ),
        line(
          LucideIcons.armchair,
          'Minimum seats',
          targets[Target.capacity].toString(),
        ),
        line(
          LucideIcons.calendar,
          'Teaching time',
          start == null ? context.tr('Flexible') : teachingTime(start),
        ),
        if (start != null && !start.isAfter(now))
          Text(
            context.tr(
              'This teaching time has passed. Choose a new date before reuse.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: Condition.warning.ink(context),
            ),
          ),
        line(
          LucideIcons.clock,
          'Duration',
          context.tr('{0} min', {'0': targets[Target.duration]!}),
        ),
        if (profile.setupMinutes > 0)
          line(
            LucideIcons.timer,
            'Setup time',
            context.tr('{0} min', {'0': profile.setupMinutes}),
          ),
        line(
          LucideIcons.calendarCheck,
          'Availability',
          context.tr(
            profile.requireAvailability
                ? 'Confirmation required'
                : 'May be unconfirmed',
          ),
        ),
      ],
    );
    final facilities = Column(
      children: [
        line(
          LucideIcons.presentation,
          'Required equipment',
          list(profile.requiredFacilities.map((f) => f.label)),
        ),
        line(
          LucideIcons.accessibility,
          'Accessibility',
          list(profile.accessibility.map((f) => f.label)),
        ),
        line(
          LucideIcons.star,
          'Preferred equipment',
          list(profile.preferredFacilities.map((f) => f.label)),
        ),
        line(
          LucideIcons.mapPin,
          'Preferred locations',
          profile.locations.isEmpty
              ? context.tr('Any location')
              : profile.locations,
        ),
      ],
    );
    final room = panel('Classroom requirements', 1, [
      LayoutBuilder(
        builder: (context, b) =>
            b.maxWidth < 720 * MediaQuery.textScalerOf(context).scale(1)
            ? Column(children: [schedule, const Divider(), facilities])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: schedule),
                  const SizedBox(width: 44),
                  Expanded(child: facilities),
                ],
              ),
      ),
    ]);
    final priorities = panel('Criterion importance', 2, [
      PriorityChart(PriorityPreview(profile.priorities)),
    ]);
    const gap = SizedBox(height: 16);
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 760 * MediaQuery.textScalerOf(context).scale(1)) {
          return Column(children: [comfort, gap, room, gap, priorities]);
        }
        return Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: comfort),
                const SizedBox(width: 16),
                Expanded(child: priorities),
              ],
            ),
            gap,
            room,
          ],
        );
      },
    );
  }
}
