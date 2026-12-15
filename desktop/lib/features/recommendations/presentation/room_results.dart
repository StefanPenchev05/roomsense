import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/evaluator.dart';
import '../domain/recommendation.dart';
import 'decision_tree.dart';
import 'evidence_text.dart';

const _gap = SizedBox(height: 14);

class ResultCard extends StatelessWidget {
  const ResultCard(
    this.result,
    this.room, {
    super.key,
    required this.inspect,
    this.compare,
    this.selected = false,
  });
  final Recommendation result;
  final RoomDecision room;
  final VoidCallback inspect;
  final VoidCallback? compare;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final r = room, rank = result.rank(r);
    final optional = context.optional(result.request, r);
    final score = r.score;
    return Panel(
      selected: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: score == null
                      ? colors.surfaceContainerHighest
                      : rank == 1
                      ? colors.primary
                      : colors.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: score == null
                    ? const Icon(LucideIcons.listFilter, size: 20)
                    : Text(
                        '$rank',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: rank == 1
                              ? colors.onPrimary
                              : colors.onPrimaryContainer,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (score != null)
                      Text(
                        context.tr(
                          result.tied(r)
                              ? 'Tied score'
                              : rank == 1
                              ? 'Best match'
                              : 'Alternative',
                        ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    Text(r.name, style: theme.textTheme.titleLarge),
                    Text(
                      '${context.whereRoom(r)} · ${context.seats(r)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (score != null)
                Flexible(
                  flex: 0,
                  child: Text(
                    context.display.percent(score / 10),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ),
            ],
          ),
          _gap,
          if (score != null) ...[
            Wrap(
              spacing: 24,
              runSpacing: 10,
              children: [
                for (final m in Metric.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        m.icon,
                        size: 17,
                        color: m.color,
                        semanticLabel: context.tr(m.label),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          context.measurement(r, m),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (r.compliance[m] != 1000)
                        Tooltip(
                          message: context.deviation(
                            result.request.profile,
                            r,
                            m,
                          ),
                          child: Icon(
                            result.request.profile.deviation(
                                      m,
                                      r.readings[m]!.value!,
                                    ) <
                                    0
                                ? LucideIcons.arrowDown
                                : LucideIcons.arrowUp,
                            size: 14,
                            color: Condition.warning.ink(context),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(context.strengths(r), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 6),
            Text(
              '${context.tr('Available including setup')} · ${context.facilities(r)}',
              style: theme.textTheme.bodySmall,
            ),
            if (optional.isNotEmpty)
              Text(optional, style: theme.textTheme.bodyMedium),
          ] else
            for (final s in r.problems)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '${context.tr(s.label)} · ${context.reason(result, r, s)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color:
                        (r.checks[s] == Verdict.fail
                                ? Condition.critical
                                : Condition.warning)
                            .ink(context),
                  ),
                ),
              ),
          const Divider(height: 22),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              if (score != null)
                Text(
                  context.tr('Readings current at {0}', {
                    '0': context.display.clock(result.at, seconds: true),
                  }),
                  style: theme.textTheme.bodySmall,
                ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (compare != null)
                    FilterChip(
                      key: ValueKey('compare-${r.id}'),
                      selected: selected,
                      label: Text(
                        context.tr('Compare'),
                        semanticsLabel: '${context.tr('Compare')} · ${r.name}',
                      ),
                      onSelected: (_) => compare!(),
                    ),
                  TextButton.icon(
                    key: ValueKey('explain-${r.id}'),
                    onPressed: inspect,
                    label: Text(
                      context.tr(
                        score == null ? 'See checks' : 'Explain score',
                      ),
                    ),
                    icon: const Icon(LucideIcons.arrowUpRight, size: 16),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RoomExplanation extends StatelessWidget {
  const RoomExplanation(
    this.result,
    this.room, {
    super.key,
    required this.close,
  });
  final Recommendation result;
  final RoomDecision room;
  final VoidCallback close;
  @override
  Widget build(BuildContext context) {
    final r = room, profile = result.request.profile;
    final theme = Theme.of(context), display = context.display;
    final rooms = RoomScope.of(context);
    final active = rooms.service?.directory.active.contains(r.id) == true;
    final optional = context.optional(result.request, r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelTitle(
                r.name,
                trailing: TextButton.icon(
                  onPressed: close,
                  icon: const Icon(LucideIcons.arrowLeft, size: 16),
                  label: Text(context.tr('Back to results')),
                ),
              ),
              Text(
                '${context.whereRoom(r)} · ${context.seats(r)} · ${context.facilities(r)}',
              ),
              Text(
                '${context.tr('Accessibility')} · ${context.accessFeatures(r)}',
              ),
              if (optional.isNotEmpty) Text(optional),
              _gap,
              Text(
                '${profile.name} · ${context.period(profile)} · ${context.tr('{0} students', {'0': profile.targets[Target.students]!})}',
              ),
              if (profile.setupMinutes > 0)
                Text(
                  context.tr('The room must be available from {0} to {1}.', {
                    '0': display.timestamp(profile.availableFrom!),
                    '1': display.timestamp(profile.endsAt!),
                  }),
                ),
              Text(
                context.tr('Evaluated {0}', {
                  '0': display.timestamp(result.at),
                }),
                style: theme.textTheme.bodySmall,
              ),
              if (active)
                Wrap(
                  spacing: 8,
                  children: [
                    if (context.can(Permission.rooms))
                      TextButton(
                        onPressed: () => rooms.open(r.id),
                        child: Text(context.tr('Room details')),
                      ),
                    if (context.can(Permission.live))
                      TextButton(
                        onPressed: () => rooms.live(r.id),
                        child: Text(context.tr('Live monitoring')),
                      ),
                    if (context.can(Permission.history))
                      TextButton(
                        onPressed: () => rooms.history({r.id}),
                        child: Text(context.tr('Analytics')),
                      ),
                  ],
                )
              else
                Text(context.tr('Current room links are unavailable.')),
            ],
          ),
        ),
        _gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelTitle(
                context.tr(
                  r.eligible ? 'Suitability score' : 'Excluded from ranking',
                ),
                trailing: r.eligible
                    ? Text(
                        display.percent(r.score! / 10),
                        style: theme.textTheme.headlineSmall,
                      )
                    : null,
              ),
              if (r.eligible) Text(context.strengths(r)),
              for (final m in Metric.values) ...[
                const Divider(height: 26),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      '${context.tr(m.label)} · ${context.measurement(r, m)}',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${context.tr('Target')} ${context.target(profile, m)}',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (r.eligible) ...[
                  LinearProgressIndicator(
                    value: r.compliance[m]! / 1000,
                    borderRadius: BorderRadius.circular(5),
                    color: m.color,
                    minHeight: 6,
                    semanticsLabel: context.tr(m.label),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr('{0} fit × {1} weight = {2}', {
                      '0': display.percent(r.compliance[m]! / 10),
                      '1': display.percent(result.weights[m]! / 10),
                      '2': context.points(r.points[m]!),
                    }),
                  ),
                ],
                Text(
                  [
                    context.deviation(profile, r, m),
                    if (r.readings[m]!.at case final t?) display.timestamp(t),
                    if (r.readings[m]!.quality == Quality.current)
                      context.tr('Current'),
                    if (r.readings[m]!.sources > 1)
                      context.tr('Mean of {0} sources · oldest time shown', {
                        '0': r.readings[m]!.sources,
                      }),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              _gap,
              if (r.eligible)
                Text(
                  '${Metric.values.map((m) => context.number(r.points[m]!)).join(' + ')} = ${context.points(r.score!)} / 100',
                  style: theme.textTheme.titleMedium,
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(context.tr('How the simulation works')),
                children: [
                  Text(
                    context.tr(
                      'Readings describe conditions at evaluation time. A critical reading in any channel blocks ranking. The simulation uses the existing demo bands independently of editable alert limits.',
                    ),
                  ),
                  _gap,
                  Text(
                    context.tr(
                      'All sources must be valid and less than {0} minutes old. The room value is their mean.',
                      {'0': staleAfter.inMinutes},
                    ),
                  ),
                  _gap,
                  Text(
                    context.tr(
                      'Fit is 100% inside your target. Outside it, fit is 100 ÷ (1 + distance ÷ scale). Flexibility changes the scale. The displayed AHP weights sum to 100%. Each contribution is rounded to a tenth before addition.',
                    ),
                  ),
                  _gap,
                  Text(
                    [
                      for (final m in Metric.values)
                        '${context.tr(m.label)} · ${display.format(m, profile.scale(m), difference: true)}',
                    ].join('   '),
                  ),
                ],
              ),
            ],
          ),
        ),
        _gap,
        DecisionTree(result, (_) {}, room: r),
      ],
    );
  }
}

class RoomComparison extends StatelessWidget {
  const RoomComparison(
    this.result,
    this.rooms, {
    super.key,
    required this.close,
  });
  final Recommendation result;
  final List<RoomDecision> rooms;
  final VoidCallback close;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), display = context.display;
    final best = rooms.first;
    String difference(RoomDecision r) {
      final gap = best.score! - r.score!;
      if (gap == 0) return context.tr('Tied score');
      final key = Metric.values.reduce(
        (a, b) =>
            best.points[a]! - r.points[a]! >= best.points[b]! - r.points[b]!
            ? a
            : b,
      );
      return context.tr(
        '{0} leads {1} by {2}. Largest advantage · {3} (+{4}).',
        {
          '0': best.name,
          '1': r.name,
          '2': context.points(gap),
          '3': context.tr(key.label),
          '4': context.points(best.points[key]! - r.points[key]!),
        },
      );
    }

    Widget row(
      String title,
      String Function(RoomDecision) value, {
      Color? color,
    }) => LayoutBuilder(
      builder: (context, b) {
        final narrow =
            b.maxWidth <
            (160 + rooms.length * 175) *
                MediaQuery.textScalerOf(context).scale(1);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              if (narrow) ...[
                for (final r in rooms)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${r.name} · ${value(r)}'),
                  ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final r in rooms)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.name, style: theme.textTheme.bodySmall),
                              Text(value(r), style: theme.textTheme.bodyLarge),
                              if (color != null) ...[
                                const SizedBox(height: 6),
                                LinearProgressIndicator(
                                  value: r.score! / 1000,
                                  color: color,
                                  semanticsLabel: r.name,
                                  borderRadius: BorderRadius.circular(5),
                                  minHeight: 6,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            context.tr('Compare classrooms'),
            trailing: TextButton(
              onPressed: close,
              child: Text(context.tr('Back to results')),
            ),
          ),
          Text(context.period(result.request.profile)),
          row(
            context.tr('Suitability score'),
            (r) => display.percent(r.score! / 10),
            color: theme.colorScheme.primary,
          ),
          for (final r in rooms.skip(1)) Text(difference(r)),
          for (final m in Metric.values) ...[
            const Divider(),
            row(
              '${context.tr(m.label)} · ${context.tr('Weight')} ${display.percent(result.weights[m]! / 10)}',
              (r) =>
                  '${context.measurement(r, m)} · ${context.tr('{0} fit', {'0': display.percent(r.compliance[m]! / 10)})} · ${context.points(r.points[m]!)}\n${context.deviation(result.request.profile, r, m)}',
            ),
          ],
          const Divider(),
          row(
            context.tr('Classroom requirements'),
            (r) =>
                '${context.whereRoom(r)} · ${context.seats(r)}\n${context.reason(result, r, Stage.period)}',
          ),
          row(context.tr('Equipment'), context.facilities),
          row(context.tr('Accessibility'), context.accessFeatures),
          row(context.tr('Comfort targets'), context.strengths),
          if (context.optional(result.request, best).isNotEmpty)
            row(
              context.tr('Optional preferences'),
              (r) => context.optional(result.request, r),
            ),
        ],
      ),
    );
  }
}
