import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/priorities.dart';

class PriorityChart extends StatelessWidget {
  const PriorityChart(this.preview, {super.key});
  final PriorityPreview preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ok = preview.consistent;
    final ink = (ok ? Condition.healthy : Condition.warning).ink(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in Metric.values) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(m.label),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                context.display.percent(100 * preview.weights[m]!),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 7),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: preview.weights[m],
              color: m.color,
              backgroundColor: colors.surfaceContainerHighest,
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    ok ? LucideIcons.circleCheck : LucideIcons.triangleAlert,
                    size: 17,
                    color: ink,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        ok
                            ? 'Consistent comparisons'
                            : 'Conflicting comparisons',
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
              if (!ok)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    context.tr('Review the comparisons between {0}.', {
                      '0': preview.conflict
                          .map((m) => context.tr(m.label))
                          .join(', '),
                    }),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                context.tr('Simulated AHP preview · Consistency ratio {0}', {
                  '0': context.display.percent(100 * preview.consistencyRatio),
                }),
                style: theme.textTheme.bodySmall,
              ),
              Text(
                context.tr(
                  'Aim for 10% or less. Lower means your choices agree more closely.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ComparisonEditor extends StatelessWidget {
  const ComparisonEditor(this.choices, this.onChange, {super.key});
  final Map<Comparison, int> choices;
  final void Function(Comparison, int) onChange;

  String _label(BuildContext context, Comparison pair, int value) {
    if (value == 0) return context.tr('Equally important');
    final criterion = context.tr((value > 0 ? pair.first : pair.second).label);
    final strength = switch (value.abs()) {
      1 => 'Moderate',
      2 => 'Strong',
      3 => 'Very strong',
      _ => 'Extreme',
    };
    return '$criterion · ${context.tr(strength)}';
  }

  @override
  Widget build(BuildContext context) {
    final preview = PriorityPreview(Priorities(choices));
    final theme = Theme.of(context);
    final pairs = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final pair in Comparison.values) ...[
          if (pair.index > 0) const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final question = context.tr('{0} or {1}?', {
                '0': context.tr(pair.first.label),
                '1': context.tr(pair.second.label),
              });
              final flagged =
                  preview.conflict.contains(pair.first) &&
                  preview.conflict.contains(pair.second);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(question, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Semantics(
                    label: question,
                    child: ChoiceButton<int>(
                      key: ValueKey('compare-${pair.name}'),
                      hint: question,
                      icon: flagged
                          ? LucideIcons.triangleAlert
                          : LucideIcons.scale,
                      label: _label(context, pair, choices[pair] ?? 0),
                      selected: choices[pair] ?? 0,
                      choices: {
                        for (final v in const [0, 1, 2, 3, 4, -1, -2, -3, -4])
                          v: _label(context, pair, v),
                      },
                      onSelect: (v) => onChange(pair, v!),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
    final chart = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(context.tr('Criterion weights')),
          PriorityChart(preview),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) =>
          bounds.maxWidth < 620 * MediaQuery.textScalerOf(context).scale(1)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [pairs, const SizedBox(height: 16), chart],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: pairs),
                const SizedBox(width: 18),
                Expanded(child: chart),
              ],
            ),
    );
  }
}
