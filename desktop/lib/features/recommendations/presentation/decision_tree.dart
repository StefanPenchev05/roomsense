import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/recommendation.dart';
import 'evidence_text.dart';

/// The same path renders the aggregate funnel and a single room's evidence.
class DecisionTree extends StatelessWidget {
  const DecisionTree(this.result, this.inspect, {super.key, this.room});
  final Recommendation result;
  final RoomDecision? room;
  final ValueChanged<RoomDecision> inspect;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = room;
    final rooms = selected == null ? result.rooms : [selected];
    final first = selected?.problems.firstOrNull;
    final total = selected == null
        ? result.ranked.length
        : selected.eligible
        ? 1
        : 0;
    Widget stage(Stage stage) {
      final entering = selected == null ? result.entering(stage) : rooms;
      final passed = entering
          .where((r) => r.checks[stage] == Verdict.pass)
          .length;
      final dropped = entering.where((r) => r.checks[stage] != Verdict.pass);
      final verdict = selected?.checks[stage];
      final issue =
          verdict == Verdict.fail ||
          dropped.any((r) => r.checks[stage] == Verdict.fail);
      final color = entering.isEmpty
          ? theme.colorScheme.outline
          : (issue
                    ? Condition.critical
                    : dropped.isEmpty
                    ? Condition.healthy
                    : Condition.warning)
                .ink(context);
      final icon = entering.isEmpty
          ? LucideIcons.minus
          : issue
          ? LucideIcons.circleX
          : dropped.isEmpty
          ? LucideIcons.circleCheck
          : LucideIcons.circleHelp;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(icon, size: 22, color: color),
              Container(
                width: 2,
                height: 34,
                color: theme.colorScheme.outlineVariant,
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text(
                      context.tr(stage.label),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      verdict == null
                          ? context.tr('{0} passed · {1} excluded', {
                              '0': passed,
                              '1': dropped.length,
                            })
                          : context.tr(
                              stage == first ? 'Excluded here' : verdict.label,
                            ),
                      style: theme.textTheme.titleSmall?.copyWith(color: color),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                if (selected != null)
                  Text(
                    context.reason(result, selected, stage),
                    style: theme.textTheme.bodyMedium,
                  )
                else ...[
                  Semantics(
                    label: context.tr(stage.label),
                    value: '$passed / ${rooms.length}',
                    child: ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: rooms.isEmpty ? 0 : passed / rooms.length,
                        borderRadius: BorderRadius.circular(5),
                        minHeight: 6,
                        color: theme.colorScheme.primary,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  if (dropped.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final r in dropped)
                            TextButton.icon(
                              icon: const Icon(
                                LucideIcons.cornerDownRight,
                                size: 15,
                              ),
                              label: Text(
                                '${r.name} · ${context.reason(result, r, stage)}',
                              ),
                              onPressed: () => inspect(r),
                            ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 18),
              ],
            ),
          ),
        ],
      );
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            context.tr(selected == null ? 'Decision tree' : 'Decision path'),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              selected == null
                  ? 'Follow the rooms that pass each check. Select a branch to see why a room left the ranking.'
                  : 'The first unmet requirement excludes this room. Other checks are shown for context.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          for (final s in Stage.values) stage(s),
          Text(
            context.tr('{0} eligible · {1} excluded', {
              '0': total,
              '1': rooms.length - total,
            }),
            style: theme.textTheme.titleMedium,
          ),
          if (selected == null)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final r in result.ranked)
                  TextButton.icon(
                    icon: const Icon(LucideIcons.arrowUpRight, size: 16),
                    label: Text(r.name),
                    onPressed: () => inspect(r),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
