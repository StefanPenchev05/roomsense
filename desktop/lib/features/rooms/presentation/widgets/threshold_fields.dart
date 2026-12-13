import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'room_common.dart';

String rangeText(BuildContext context, Metric metric, Bands limits) {
  String number(double value) => context.display.format(metric, value);
  final (lc, lw, hw, hc) = limits;
  return metric.twoSided
      ? '${number(lw)} – < ${number(hw)}'
      : '< ${number(hw)}';
}

/// Draft entries stay in the displayed unit until the user commits. Keep
/// original doubles for untouched fields, even at low display precision.
class LimitDraft {
  LimitDraft(this.metric, this.original, this.display) {
    final (a, b, c, d) = original;
    raw = [a, b, c, d];
    fields = [for (final v in raw) _text(v)];
  }
  final Metric metric;
  final Bands original;
  final DisplayFormat display;
  late final List<double> raw;
  late final List<String> fields;
  String _text(double n) {
    final digits = display
        .convert(metric, n)
        .toStringAsFixed(6)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return display.french ? digits.replaceAll('.', ',') : digits;
  }

  double _value(int i) {
    if (fields[i] == _text(raw[i])) return raw[i];
    final v = double.tryParse(fields[i].replaceAll(',', '.')) ?? double.nan;
    return display.unit(metric) == '°F' ? (v - 32) / 1.8 : v;
  }

  Bands get bands => (_value(0), _value(1), _value(2), _value(3));
  bool get valid => metric.validBands(bands);
}

class ThresholdFields extends StatelessWidget {
  const ThresholdFields(this.overrides, this.onChanged, {super.key});
  final Map<Metric, LimitDraft> overrides;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(
            'Custom limits apply to new readings only. Earlier readings keep their original status.',
          ),
          style: theme.textTheme.bodyMedium,
        ),
        for (final metric in Metric.values) ...[
          roomGap,
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(metric.icon, size: 18, color: metric.color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${context.tr(metric.label)} (${context.display.unit(metric)})',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      context.tr('Custom'),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(width: 6),
                    Switch.adaptive(
                      key: ValueKey('custom-${metric.name}'),
                      value: overrides.containsKey(metric),
                      onChanged: (v) {
                        if (v) {
                          overrides[metric] = LimitDraft(
                            metric,
                            metric.bands,
                            context.display,
                          );
                        } else {
                          overrides.remove(metric);
                        }
                        onChanged();
                      },
                    ),
                  ],
                ),
                if (overrides[metric] case final draft?) ...[
                  roomGap,
                  RoomGrid(
                    [
                      for (var i = metric.twoSided ? 0 : 2; i < 4; i++)
                        TextFormField(
                          key: ValueKey('${metric.name}-$i'),
                          initialValue: draft.fields[i],
                          style: theme.textTheme.bodyMedium,
                          decoration: InputDecoration(
                            labelText: context.tr(
                              const [
                                'Critical below',
                                'Warning below',
                                'Warning from',
                                'Critical from',
                              ][i],
                            ),
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (v) {
                            draft.fields[i] = v;
                            onChanged();
                          },
                        ),
                    ],
                    minimum: 132,
                    maxColumns: 4,
                  ),
                  if (!draft.valid)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        context.tr(switch (metric) {
                          Metric.temperature =>
                            context.display.unit(metric) == '°F'
                                ? 'Use increasing values from −148 to 302 °F.'
                                : 'Use increasing values from −100 to 150 °C.',
                          Metric.humidity =>
                            'Use increasing values from 0 to 100%.',
                          Metric.co2 => 'Use increasing values above 0 and up to 1,000,000 ppm.',
                          Metric.noise =>
                            'Use increasing values above 0 and up to 200 dBA.',
                        }),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ] else
                  Text(
                    context.tr('Default range · {0}', {
                      '0': rangeText(context, metric, metric.bands),
                    }),
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: overrides.isEmpty
                ? null
                : () {
                    overrides.clear();
                    onChanged();
                  },
            icon: const Icon(LucideIcons.rotateCcw, size: 16),
            label: Text(context.tr('Restore defaults')),
          ),
        ),
      ],
    );
  }
}
