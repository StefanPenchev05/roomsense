import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../application/monitoring_report.dart';
import 'inspection.dart';

enum _Match {
  healthy('Healthy'),
  warning('Warning'),
  critical('Critical'),
  unavailable('Unavailable');

  const _Match(this.label);
  final String label;
  bool matches(Reading reading) => switch (this) {
    healthy => reading.condition == Condition.healthy,
    warning => reading.condition == Condition.warning,
    critical => reading.condition == Condition.critical,
    unavailable => reading.condition == Condition.unknown,
  };
}

class RecentReadings extends StatefulWidget {
  const RecentReadings(this.report, {super.key});
  final MonitoringReport report;
  @override
  State<RecentReadings> createState() => _RecentReadingsState();
}

class _RecentReadingsState extends State<RecentReadings> {
  _Match? _filter;
  int _limit = 12;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = widget.report.recent
        .where((reading) => _filter?.matches(reading) ?? true)
        .take(_limit + 1)
        .toList();
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            context.tr('Recent readings'),
            trailing: ChoiceButton<_Match>(
              label: _filter == null
                  ? context.tr('All conditions')
                  : context.tr(_filter!.label),
              hint: context.tr('Filter recent readings'),
              all: context.tr('All conditions'),
              selected: _filter,
              choices: {
                for (final match in _Match.values)
                  match: context.tr(match.label),
              },
              icon: LucideIcons.listFilter,
              onSelect: (filter) => setState(() {
                _filter = filter;
                _limit = 12;
              }),
            ),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  context.tr('No matching readings in this period'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, bounds) {
                final wide =
                    bounds.maxWidth >=
                    740 * MediaQuery.textScalerOf(context).scale(14) / 14;
                Widget row(Reading? reading) {
                  final trace = reading?.trace;
                  final metric = trace?.metric;
                  final time = reading == null
                      ? context.tr('Time')
                      : context.display.clock(reading.time, seconds: true);
                  final device = trace?.sensor?.device.id ?? '—';
                  final sensor = trace?.sensorId ?? '—';
                  final style = reading == null
                      ? theme.textTheme.bodySmall
                      : theme.textTheme.bodyMedium?.copyWith(fontSize: 13);
                  final badge = reading == null
                      ? Text(context.tr('Condition'), style: style)
                      : reading.condition == Condition.unknown
                      ? Text(
                          context.tr(reading.quality.label),
                          style: theme.textTheme.bodySmall,
                        )
                      : StatusBadge(reading.condition);
                  Widget cell(Widget child, int flex) => Expanded(
                    flex: flex,
                    child: Align(alignment: Alignment.centerLeft, child: child),
                  );
                  return Container(
                    color: reading == null
                        ? theme.colorScheme.surfaceContainerLow
                        : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    child: wide
                        ? Row(
                            children: [
                              cell(Text(time, style: style), 13),
                              cell(
                                Text(
                                  trace?.room.name ?? context.tr('Room'),
                                  style: style,
                                ),
                                17,
                              ),
                              cell(
                                Text(
                                  trace == null ? context.tr('Device') : device,
                                  style: style,
                                ),
                                11,
                              ),
                              cell(
                                Text(
                                  trace == null ? context.tr('Sensor') : sensor,
                                  style: style,
                                ),
                                12,
                              ),
                              cell(
                                Row(
                                  children: [
                                    if (metric != null) ...[
                                      Icon(
                                        metric.icon,
                                        size: 15,
                                        color: metric.color,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: Text(
                                        metric == null
                                            ? context.tr('Measurement')
                                            : context.tr(metric.label),
                                        style: style,
                                      ),
                                    ),
                                  ],
                                ),
                                20,
                              ),
                              cell(
                                Text(
                                  reading == null
                                      ? context.tr('Value')
                                      : readingValue(context, reading),
                                  style: reading == null
                                      ? style
                                      : theme.textTheme.titleSmall,
                                ),
                                13,
                              ),
                              cell(badge, 16),
                              SizedBox(
                                width: 14,
                                child: reading == null
                                    ? null
                                    : Icon(
                                        LucideIcons.chevronRight,
                                        size: 14,
                                        color: theme.colorScheme.outline,
                                      ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${trace!.room.name} · ${context.tr(metric!.label)}',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    readingValue(context, reading!),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  badge,
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '$time · $device · $sensor',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                  );
                }

                return Column(
                  children: [
                    if (wide) row(null),
                    for (final r in rows.take(_limit)) ...[
                      if (r != rows.first) const Divider(),
                      Semantics(
                        button: true,
                        child: InkWell(
                          onTap: () => inspectReading(context, r),
                          borderRadius: BorderRadius.circular(8),
                          child: row(r),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          if (rows.length > _limit || _limit > 12)
            Align(
              alignment: Alignment.center,
              child: Wrap(
                children: [
                  if (rows.length > _limit)
                    TextButton(
                      onPressed: () => setState(() => _limit += 12),
                      child: Text(context.tr('Show more')),
                    ),
                  if (_limit > 12)
                    TextButton(
                      onPressed: () => setState(() => _limit = 12),
                      child: Text(context.tr('Show fewer')),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
