import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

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
        ? 'Paused'
        : feed.failed
        ? 'Error'
        : data == null
        ? 'Syncing'
        : offline
        ? 'Interrupted'
        : data.groups.isEmpty
        ? 'Idle'
        : !reporting
        ? 'No signal'
        : 'Live';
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
                'Live monitoring',
                style: theme.textTheme.headlineMedium,
              ),
            ),
            Semantics(
              liveRegion: true,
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
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: status.ink(context),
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
            if (data != null)
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: Tooltip(
                  message:
                      'Last successful sync · ${timestamp(data.snapshot.syncedAt)}',
                  child: Text(
                    '${paused ? "Frozen at" : "Updated"} ${clock(data.snapshot.syncedAt, seconds: true)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ChoiceButton<Duration>(
              label: 'Every ${model.interval.inSeconds}s',
              hint: 'Refresh interval',
              icon: LucideIcons.timer,
              selected: model.interval,
              onSelect: (value) => model.setInterval(value!),
              choices: {
                for (final seconds in [5, 10, 15, 30])
                  Duration(seconds: seconds): 'Every $seconds seconds',
              },
            ),
            IconButton.outlined(
              tooltip: 'Refresh readings',
              onPressed: feed.loading ? null : model.refresh,
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                minimumSize: const Size(36, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              icon: feed.loading
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.refreshCw, size: 16),
            ),
            FilledButton.icon(
              onPressed: data == null || data.groups.isEmpty
                  ? null
                  : model.togglePause,
              icon: Icon(
                paused ? LucideIcons.play : LucideIcons.pause,
                size: 15,
              ),
              label: Text(paused ? 'Resume' : 'Pause'),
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
    final channels = report.sensors;
    final supported = {
      for (final c in channels)
        if (model.sensorId == null || model.sensorId == c.sensor.sensorId)
          c.metric: c.metric.label,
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
                  ? 'All rooms'
                  : selected.length == 1
                  ? rooms[selected.first]!
                  : '${selected.length} rooms',
              hint: 'Filter rooms',
              icon: LucideIcons.building2,
              all: 'All rooms',
              choices: rooms,
              multiple: selected,
              onChange: model.selectRooms,
            ),
            ChoiceButton<String>(
              label: model.deviceId ?? 'All devices',
              hint: 'Filter devices',
              icon: LucideIcons.cpu,
              all: 'All devices',
              selected: model.deviceId,
              choices: {
                for (final room in report.snapshot.rooms)
                  for (final d in room.devices)
                    if (report.devices.contains(d))
                      d.id:
                          '${d.id} · ${room.name}${d.connected ? "" : " · Offline"}',
              },
              onSelect: model.selectDevice,
            ),
            ChoiceButton<String>(
              label: model.sensorId ?? 'All sensors',
              hint: 'Filter sensors',
              icon: LucideIcons.radio,
              all: 'All sensors',
              selected: model.sensorId,
              choices: {
                for (final c in channels)
                  ?c.sensor.sensorId:
                      '${c.sensor.sensorId} · ${c.metric.label} · ${c.room.name}',
              },
              onSelect: model.selectSensor,
            ),
            ChoiceButton<Metric>(
              label: measurements.isEmpty
                  ? 'Measurements'
                  : measurements.length == 1
                  ? measurements.first.label
                  : '${measurements.length} metrics',
              hint: 'Filter measurements',
              icon: LucideIcons.slidersHorizontal,
              all: 'All supported measurements',
              choices: supported,
              multiple: measurements,
              onChange: model.selectMetrics,
            ),
            if (model.filtered)
              IconButton(
                tooltip: 'Reset filters',
                onPressed: model.resetFilters,
                icon: const Icon(LucideIcons.rotateCcw, size: 16),
              ),
          ],
        ),
        _Periods(model),
      ],
    );
  }
}

/// Shared single-choice and checkable menu. An empty set means all items.
class ChoiceButton<T extends Object> extends StatelessWidget {
  const ChoiceButton({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.choices,
    this.all,
    this.selected,
    this.multiple,
    this.onChange,
    this.onSelect,
  });
  final String label;
  final String hint;
  final IconData icon;
  final Map<T, String> choices;
  final String? all;
  final T? selected;
  final Set<T>? multiple;
  final ValueChanged<Set<T>>? onChange;
  final ValueChanged<T?>? onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final checked = multiple;
    final active =
        all != null && (selected != null || checked?.isNotEmpty == true);
    Widget option(T? key, String name) {
      final marked = checked == null
          ? key == selected
          : key == null
          ? checked.isEmpty
          : checked.contains(key);
      return MenuItemButton(
        closeOnActivate: checked == null || key == null,
        leadingIcon: SizedBox.square(
          dimension: 18,
          child: marked
              ? Icon(LucideIcons.check, size: 16, color: colors.primary)
              : null,
        ),
        onPressed: () {
          if (checked == null) {
            onSelect!(key);
            return;
          }
          final next = {...checked};
          if (key == null) {
            next.clear();
          } else if (!next.remove(key)) {
            next.add(key);
          }
          onChange!(
            next.length == choices.length && choices.length > 1 ? {} : next,
          );
        },
        child: Semantics(
          selected: marked,
          child: Text(name, style: theme.textTheme.bodyMedium),
        ),
      );
    }

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: const WidgetStatePropertyAll(Color(0x30243867)),
        side: WidgetStatePropertyAll(BorderSide(color: colors.outlineVariant)),
        maximumSize: const WidgetStatePropertyAll(Size(400, 430)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      menuChildren: [
        if (all != null) option(null, all!),
        for (final e in choices.entries) option(e.key, e.value),
        if (checked != null)
          MenuItemButton(
            onPressed: () {},
            leadingIcon: const SizedBox(width: 18),
            child: Text(
              'Done',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.primary,
              ),
            ),
          ),
      ],
      builder: (context, controller, child) => Tooltip(
        message: hint,
        child: OutlinedButton(
          onPressed: choices.isEmpty
              ? null
              : controller.isOpen
              ? controller.close
              : controller.open,
          style: OutlinedButton.styleFrom(
            foregroundColor: active ? colors.primary : colors.onSurface,
            backgroundColor: active
                ? Color.alphaBlend(
                    colors.primary.withValues(alpha: .065),
                    colors.surface,
                  )
                : colors.surface,
            side: BorderSide(
              color: active
                  ? colors.primary.withValues(alpha: .36)
                  : colors.outlineVariant,
            ),
            minimumSize: const Size(36, 36),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            textStyle: theme.textTheme.titleSmall?.copyWith(fontSize: 13),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: active ? colors.primary : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Flexible(child: Text(label)),
              const SizedBox(width: 9),
              Icon(LucideIcons.chevronDown, size: 14, color: colors.outline),
            ],
          ),
        ),
      ),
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
                        period.label,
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
