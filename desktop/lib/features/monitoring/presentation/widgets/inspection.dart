import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import 'package:roomsense/features/rooms/presentation/room_scope.dart';

import '../../application/monitoring_report.dart';

String readingLabel(BuildContext context, Reading reading) =>
    reading.quality == Quality.received
    ? context.tr(reading.condition.label)
    : context.tr(reading.quality.label);

String readingValue(BuildContext context, Reading reading) =>
    reading.value == null
    ? '—'
    : context.display.format(reading.trace.metric, reading.value!);

/// Inspection captures a specific packet, even when the feed advances.
Future<void> inspectReading(BuildContext context, Reading reading) {
  final trace = reading.trace;
  final source = trace.sensor;
  final stats = trace.statistics;
  final metric = trace.metric;
  return _dialog(
    context,
    metric,
    context.tr('{0} reading', {'0': context.tr(metric.label)}),
    [
      Text(trace.room.name, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            readingValue(context, reading),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          if (reading.condition != Condition.unknown)
            StatusBadge(reading.condition)
          else
            Text(readingLabel(context, reading)),
        ],
      ),
      const SizedBox(height: 14),
      _Field(
        reading.value == null ? context.tr('Checked') : context.tr('Received'),
        context.display.timestamp(reading.time),
      ),
      if (source != null) ...[
        _Field(context.tr('Device'), source.device.id),
        _Field(context.tr('Sensor'), trace.sensorId),
        _Field(context.tr('Quality'), context.tr(reading.quality.label)),
        _Field(
          context.tr('Last received'),
          source.lastReading == null
              ? context.tr('Never')
              : context.display.timestamp(source.lastReading!),
        ),
      ],
      if (stats != null) ...[
        const Divider(height: 24),
        _Field(
          context.tr('Period minimum'),
          context.display.format(metric, stats.min),
        ),
        _Field(
          context.tr('Period average'),
          context.display.format(metric, stats.avg),
        ),
        _Field(
          context.tr('Period maximum'),
          context.display.format(metric, stats.max),
        ),
        _Field(
          context.tr('Outside healthy range'),
          context.tr('{0} of {1} samples', {
            '0': stats.violations,
            '1': stats.count,
          }),
        ),
      ],
      _Thresholds(metric, trace.room.bands(metric, reading.time)),
      Builder(
        builder: (dialog) => LinkButton(context.tr('Room details'), () {
          Navigator.pop(dialog);
          RoomScope.of(context).open(trace.room.id);
        }),
      ),
    ],
  );
}

Future<void> showLimits(BuildContext context, List<Trace> traces) {
  final metric = traces.first.metric;
  return _dialog(
    context,
    metric,
    context.tr('{0} thresholds', {'0': context.tr(metric.label)}),
    [
      if (traces.map((t) => t.room.bands(metric)).toSet().length == 1) ...[
        Text(
          context.tr(
            'Shaded areas on the chart mark warning and critical ranges.',
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        _Thresholds(metric, traces.first.room.bands(metric)),
      ] else ...[
        Text(
          context.tr(
            'Limits vary by room. Select a room to see its shaded ranges.',
          ),
        ),
        for (final room in traces.map((t) => t.room).toSet()) ...[
          const SizedBox(height: 14),
          Text(room.name, style: Theme.of(context).textTheme.titleMedium),
          _Thresholds(metric, room.bands(metric)),
        ],
      ],
      const Divider(height: 24),
      Text(
        context.tr('Current readings'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      for (final trace in traces)
        _Field(
          '${trace.room.name} · ${trace.sensorId}',
          '${readingValue(context, trace.latest)} · ${readingLabel(context, trace.latest)}',
        ),
    ],
  );
}

Future<void> _dialog(
  BuildContext context,
  Metric metric,
  String title,
  List<Widget> children,
) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    constraints: const BoxConstraints(maxWidth: 490, maxHeight: 680),
    insetPadding: const EdgeInsets.all(18),
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(metric.icon, size: 20, color: metric.color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: context.tr('Close inspection'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(LucideIcons.x, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

class _Field extends StatelessWidget {
  const _Field(this.name, this.value);
  final String name, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 10,
      runSpacing: 4,
      children: [
        Text(name, style: Theme.of(context).textTheme.bodyMedium),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}

class _Thresholds extends StatelessWidget {
  const _Thresholds(this.metric, this.bands);
  final Bands bands;
  final Metric metric;
  @override
  Widget build(BuildContext context) {
    final (lc, lw, hw, hc) = bands;
    String number(double value) =>
        context.display.format(metric, value, units: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        Text(
          context.tr('Thresholds ({0})', {'0': context.display.unit(metric)}),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        for (final (state, limits) in [
          (
            Condition.healthy,
            metric.twoSided
                ? context.tr('{0} to < {1}', {'0': number(lw), '1': number(hw)})
                : '< ${number(hw)}',
          ),
          (
            Condition.warning,
            context.tr('{0}{1} to < {2}', {
              '0': metric.twoSided
                  ? context.tr('{0} to < {1}  or  ', {
                      '0': number(lc),
                      '1': number(lw),
                    })
                  : '',
              '1': number(hw),
              '2': number(hc),
            }),
          ),
          (
            Condition.critical,
            '${metric.twoSided ? context.tr('< {0}  or  ', {'0': number(lc)}) : ""}≥ ${number(hc)}',
          ),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                StatusBadge(state),
                Text(limits, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
      ],
    );
  }
}
