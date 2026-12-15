import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/rooms/presentation/widgets/room_common.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/teaching/domain/priorities.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/recommendation.dart';
import 'evidence_text.dart';

class RequestCard extends StatelessWidget {
  const RequestCard(
    this.request, {
    super.key,
    required this.book,
    required this.now,
    required this.select,
    required this.apply,
    required this.adjust,
    required this.run,
    required this.openTeaching,
    required this.busy,
    required this.result,
    required this.historical,
    required this.temporary,
  });
  final Request request;
  final TeachingBook book;
  final DateTime now;
  final Recommendation? result;
  final bool historical, busy, temporary;
  final ValueChanged<TeachingProfile> select;
  final ValueChanged<Request> apply;
  final VoidCallback adjust, run, openTeaching;

  @override
  Widget build(BuildContext context) {
    final p = request.profile;
    final theme = Theme.of(context), display = context.display;
    final preview = PriorityPreview(p.priorities);
    final weights = result?.weights ?? preview.tenths;
    final valid = request.validAt(now);
    final zone = context.prefs.get(Pref.zone);
    const gap = SizedBox(height: 12);
    final canGenerate = valid && preview.consistent && !busy;
    final requestInfo = [
      context.tr('{0} students', {'0': p.targets[Target.students]!}),
      context.tr('{0} seats', {'0': p.targets[Target.capacity]!}),
      context.tr('{0} min', {'0': p.targets[Target.duration]!}),
      if (p.setupMinutes != 0)
        '${context.tr('Setup time')} · ${context.tr('{0} min', {'0': p.setupMinutes})}',
    ];
    Widget facts() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in {
          'Required equipment': context.labels(
            p.requiredFacilities.map((f) => f.label),
          ),
          'Accessibility requirements': context.labels(
            p.accessibility.map((f) => f.label),
          ),
          'Preferred equipment': context.labels(
            p.preferredFacilities.map((f) => f.label),
          ),
          request.requireLocation
              ? 'Required location'
              : 'Preferred locations': request.locations.isEmpty
              ? context.tr('Any location')
              : p.locations,
          'Flexibility': context.tr(p.flexibility.label),
        }.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${context.tr(entry.key)} · ${entry.value}'),
          ),
        if (p.description.isNotEmpty)
          Text(p.description, style: theme.textTheme.bodySmall),
        Text(
          context.tr(
            'Only confirmed periods are ranked. Optional matches do not add points.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
    Widget targets() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in Metric.values) ...[
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                '${context.tr(m.label)} · ${context.target(p, m)}',
                style: theme.textTheme.titleSmall,
              ),
              Text(
                display.percent(weights[m]! / 10),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: weights[m]! / 1000,
            color: m.color,
            minHeight: 5,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: context.tr(m.label),
          ),
          gap,
        ],
        Text(
          context.tr(
            preview.consistent
                ? 'Consistent comparisons'
                : 'Conflicting comparisons',
          ),
          style: theme.textTheme.titleSmall?.copyWith(
            color: (preview.consistent ? Condition.healthy : Condition.warning)
                .ink(context),
          ),
        ),
        Text(
          context.tr('Simulated AHP preview · Consistency ratio {0}', {
            '0': display.percent(
              100 * (result?.ratio ?? preview.consistencyRatio),
            ),
          }),
          style: theme.textTheme.bodySmall,
        ),
        Text(
          context.tr(
            'Higher weights give a comfort target more influence on the score.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (historical || book.profiles.isEmpty)
                    Text(p.name, style: theme.textTheme.titleLarge)
                  else
                    ChoiceButton<int>(
                      key: const ValueKey('request-profile'),
                      icon: LucideIcons.bookOpen,
                      label: p.name,
                      hint: context.tr('Switch profile'),
                      selected: p.id,
                      choices: {
                        for (final profile in book.profiles)
                          profile.id: profile.id == book.activeId
                              ? '${profile.name} · ${context.tr('Active profile')}'
                              : profile.name,
                      },
                      onSelect: (id) =>
                          select(book.profiles.firstWhere((e) => e.id == id)),
                    ),
                  if (temporary && !historical)
                    Text(
                      context.tr('This request only'),
                      style: theme.textTheme.bodySmall,
                    ),
                  if (!historical)
                    TextButton.icon(
                      key: const ValueKey('adjust-request'),
                      onPressed: busy ? null : adjust,
                      icon: const Icon(LucideIcons.slidersHorizontal, size: 16),
                      label: Text(context.tr('Adjust request')),
                    ),
                ],
              ),
              if (!historical)
                FilledButton.icon(
                  key: const ValueKey('run-request'),
                  onPressed: canGenerate ? run : null,
                  icon: Icon(
                    result == null ? LucideIcons.search : LucideIcons.refreshCw,
                    size: 16,
                  ),
                  label: Text(
                    context.tr(
                      busy
                          ? 'Evaluating rooms…'
                          : result == null
                          ? 'Find classrooms'
                          : 'Refresh results',
                    ),
                  ),
                ),
            ],
          ),
          gap,
          Wrap(
            spacing: 22,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${context.period(p)} · ${zone == 'system' ? context.tr('System time zone') : zone}',
                style: theme.textTheme.titleMedium,
              ),
              Text(requestInfo.join(' · ')),
            ],
          ),
          if (request.locations.isNotEmpty && !historical)
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text(
                  '${context.tr('Require location')} · ${p.locations}',
                ),
                selected: request.requireLocation,
                onSelected: (v) => apply(Request(p, requireLocation: v)),
              ),
            ),
          if (!historical && (!preview.consistent || !valid))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  context.tr(
                    !preview.consistent
                        ? 'Conflicting comparisons. Revise importance before ranking classrooms.'
                        : 'Select a future period including setup time.',
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: Condition.warning.ink(context),
                  ),
                ),
              ),
            ),
          ExpansionTile(
            key: ValueKey((request, result == null)),
            initiallyExpanded: result == null,
            tilePadding: EdgeInsets.zero,
            title: Text(
              context.tr('Requirements and AHP weights'),
              style: theme.textTheme.titleMedium,
            ),
            children: [
              RoomGrid([facts(), targets()], minimum: 318, maxColumns: 2),
              gap,
            ],
          ),
          if (!historical)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(LucideIcons.graduationCap, size: 16),
                onPressed: openTeaching,
                label: Text(context.tr('Open Teacher preferences')),
              ),
            ),
        ],
      ),
    );
  }
}
