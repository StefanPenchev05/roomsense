import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../application/monitoring_report.dart';
import '../monitoring_controller.dart';

class LiveHeader extends StatelessWidget {
  const LiveHeader(this.model, {super.key});
  final MonitoringController model;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = model.report;
    final feed = model.feed;
    final offline = feed.failed || data?.cached == true;
    final paused = model.paused;
    final reporting =
        data?.groups.values
            .expand((traces) => traces)
            .any((trace) => trace.quality == Quality.received) ??
        false;
    final status = offline
        ? Condition.critical
        : paused
        ? Condition.warning
        : !reporting
        ? Condition.unknown
        : Condition.healthy;
    final label = paused
        ? context.tr('Paused')
        : feed.failed
        ? context.tr('Error')
        : data == null
        ? context.tr('Connecting to sensors…')
        : offline
        ? context.tr('Interrupted')
        : data.groups.isEmpty
        ? context.tr('Idle')
        : !reporting
        ? context.tr('No signal')
        : !feed.automatic
        ? context.tr('Manual')
        : context.tr('Live');
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(
                context.tr('Live monitoring'),
                style: theme.textTheme.headlineMedium,
              ),
            ),
            Semantics(
              liveRegion: !feed.initialLoading,
              excludeSemantics: feed.initialLoading,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: status.color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Dot(status, size: 7),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: status.ink(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (data != null && data.times.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: Tooltip(
                  message: context.tr('Last successful sync · {0}', {
                    '0': context.display.timestamp(data.snapshot.syncedAt),
                  }),
                  child: Text(
                    '${paused ? context.tr('Frozen at') : context.tr('Updated')} ${context.display.clock(data.snapshot.syncedAt, seconds: true)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            if (feed.automatic)
              ChoiceButton<Duration>(
                label: context.tr('Every {0}s', {
                  '0': model.interval.inSeconds,
                }),
                hint: context.tr('Refresh interval'),
                icon: LucideIcons.timer,
                selected: model.interval,
                onSelect: (value) => model.setInterval(value!),
                choices: {
                  for (final seconds in [5, 10, 15, 30])
                    Duration(seconds: seconds): context.tr(
                      'Every {0} seconds',
                      {'0': seconds},
                    ),
                },
              ),
            IconButton.outlined(
              tooltip: context.tr('Refresh readings'),
              onPressed: feed.loading ? null : model.refresh,
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                minimumSize: const Size(36, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              icon:
                  feed.loading &&
                      data != null &&
                      !MediaQuery.disableAnimationsOf(context)
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      LucideIcons.refreshCw,
                      size: 16,
                      semanticLabel: context.tr('Refresh readings'),
                    ),
            ),
            FilledButton.icon(
              onPressed: data == null || data.groups.isEmpty
                  ? null
                  : model.togglePause,
              icon: Icon(
                paused ? LucideIcons.play : LucideIcons.pause,
                size: 15,
              ),
              label: Text(paused ? context.tr('Resume') : 'Pause'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                minimumSize: const Size(88, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                textStyle: theme.textTheme.labelLarge,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class MonitoringFilters extends StatelessWidget {
  const MonitoringFilters(this.model, {super.key});
  final MonitoringController model;
  @override
  Widget build(BuildContext context) {
    final report = model.report!;
    final rooms = {for (final r in report.snapshot.rooms) r.id: r.name};
    String deviceLabel(Device device, Room room) {
      final status = device.linkAt(report.now, unknown: report.cached);
      final label = '${device.id} · ${room.name}';
      return status == LinkState.online
          ? label
          : '$label · ${context.tr(status.label)}';
    }

    final channels = report.sensors;
    final supported = {
      for (final c in channels)
        if (model.sensorId == null || model.sensorId == c.sensor.sensorId)
          c.metric: context.tr(c.metric.label),
    };
    final selected = model.roomIds;
    final measurements = model.metrics;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceButton<String>(
              label: selected.isEmpty
                  ? context.tr('All rooms')
                  : selected.length == 1
                  ? rooms[selected.first]!
                  : context.tr('{0} rooms', {'0': selected.length}),
              hint: context.tr('Filter rooms'),
              icon: LucideIcons.building2,
              all: context.tr('All rooms'),
              choices: rooms,
              multiple: selected,
              onChange: model.selectRooms,
            ),
            ChoiceButton<String>(
              label: model.deviceId ?? context.tr('All devices'),
              hint: context.tr('Filter devices'),
              icon: LucideIcons.cpu,
              all: context.tr('All devices'),
              selected: model.deviceId,
              choices: {
                for (final room in report.snapshot.rooms)
                  for (final d in room.devices)
                    if (report.devices.contains(d)) d.id: deviceLabel(d, room),
              },
              onSelect: model.selectDevice,
            ),
            ChoiceButton<String>(
              label: model.sensorId ?? context.tr('All sensors'),
              hint: context.tr('Filter sensors'),
              icon: LucideIcons.radio,
              all: context.tr('All sensors'),
              selected: model.sensorId,
              choices: {
                for (final c in channels)
                  ?c.sensor.sensorId:
                      '${c.sensor.sensorId} · ${context.tr(c.metric.label)} · ${c.room.name}',
              },
              onSelect: model.selectSensor,
            ),
            ChoiceButton<Metric>(
              label: measurements.isEmpty
                  ? context.tr('Measurements')
                  : measurements.length == 1
                  ? context.tr(measurements.first.label)
                  : context.tr('{0} metrics', {'0': measurements.length}),
              hint: context.tr('Filter measurements'),
              icon: LucideIcons.slidersHorizontal,
              all: context.tr('All supported measurements'),
              choices: supported,
              multiple: measurements,
              onChange: model.selectMetrics,
            ),
            IconButton.outlined(
              tooltip: context.tr('Related alerts'),
              icon: Icon(
                LucideIcons.bell,
                size: 16,
                semanticLabel: context.tr('Related alerts'),
              ),
              onPressed: () => AlertScope.of(context).open(
                AlertRequest(
                  room: selected.singleOrNull,
                  device: model.deviceId,
                  sensor: model.sensorId,
                  metric: measurements.singleOrNull,
                ),
              ),
            ),
            if (model.filtered)
              IconButton(
                tooltip: context.tr('Reset filters'),
                onPressed: model.resetFilters,
                icon: Icon(
                  LucideIcons.rotateCcw,
                  size: 16,
                  semanticLabel: context.tr('Reset filters'),
                ),
              ),
          ],
        ),
        _Periods(model),
      ],
    );
  }
}

class _Periods extends StatelessWidget {
  const _Periods(this.model);
  final MonitoringController model;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Wrap(
          children: [
            for (final period in Window.values)
              Semantics(
                selected: model.window == period,
                button: true,
                child: Material(
                  color: model.window == period
                      ? colors.surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  elevation: model.window == period ? 1 : 0,
                  shadowColor: const Color(0x30203250),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => model.selectWindow(period),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 30,
                        minWidth: 46,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Text(
                        context.tr(period.label),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: model.window == period
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
