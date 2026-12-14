import 'package:roomsense/features/devices/presentation/device_info.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../domain/room_directory.dart';
import '../room_scope.dart';
import 'room_common.dart';
import 'room_comparison.dart';

enum _Sort { attention, name, devices, latest }

class RoomBrowser extends StatefulWidget {
  const RoomBrowser({
    super.key,
    required this.report,
    required this.directory,
    required this.hide,
    required this.onAdd,
    required this.onRefresh,
  });
  final OverviewReport report;
  final RoomDirectory? directory;
  final bool hide;
  final VoidCallback? onAdd, onRefresh;
  @override
  State<RoomBrowser> createState() => _RoomBrowserState();
}

class _RoomBrowserState extends State<RoomBrowser> {
  final search = TextEditingController();
  String? filter;
  _Sort order = _Sort.attention;
  static const _key = 'rooms-browser';
  late final PageStorageBucket storage;
  @override
  void initState() {
    super.initState();
    storage = PageStorage.of(context);
    if (storage.readState(context, identifier: _key) case (
      String text,
      String? status,
      _Sort sort,
    )) {
      search.text = text;
      filter = status;
      order = sort;
    }
  }

  @override
  void dispose() {
    storage.writeState(context, (search.text, filter, order), identifier: _key);
    search.dispose();
    super.dispose();
  }

  List<Room> _visible(BuildContext context) {
    final report = widget.report;
    final query = search.text.trim().toLowerCase();
    final list = report.rooms.where((r) {
      final info = widget.directory?.entries[r.id];
      final text = [
        r.name,
        r.id,
        info?.code,
        info?.location,
        info?.description,
        if (info != null) context.tr(info.kind.label),
        ...r.devices.map((d) => d.id),
      ].join(' ').toLowerCase();
      if (!text.contains(query)) return false;
      return switch (filter) {
        null => true,
        'offline' => r.onlineAt(report.now) < r.devices.length,
        'empty' => r.devices.isEmpty,
        'gaps' => Metric.values.any(
          (m) => r
              .current(m)
              .any((s) => s.availability(report.now) != Availability.current),
        ),
        _ => report.status(r).name == filter,
      };
    }).toList();
    const priority = [
      Condition.critical,
      Condition.warning,
      Condition.unknown,
      Condition.healthy,
    ];
    list.sort((a, b) {
      final by = switch (order) {
        _Sort.attention =>
          priority
              .indexOf(report.status(a))
              .compareTo(priority.indexOf(report.status(b))),
        _Sort.name => 0,
        _Sort.devices => b.devices.length.compareTo(a.devices.length),
        _Sort.latest =>
          (b.lastMeasurement?.microsecondsSinceEpoch ?? 0).compareTo(
            a.lastMeasurement?.microsecondsSinceEpoch ?? 0,
          ),
      };
      return by != 0
          ? by
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = widget.report;
    final visible = _visible(context);
    final options = {
      for (final state in Condition.values) state.name: context.tr(state.label),
      'empty': context.tr('No devices'),
      'offline': context.tr('Devices offline'),
      'gaps': context.tr('Reading issues'),
    };
    final sorts = {
      _Sort.attention: context.tr('Needs attention'),
      _Sort.name: context.tr('Name A–Z'),
      _Sort.devices: context.tr('Most devices'),
      _Sort.latest: context.tr('Latest reading'),
    };
    final scope = RoomScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Rooms'),
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    '{rooms} monitored · {online} devices online · {offline} offline',
                    {
                      'rooms': report.rooms
                          .where((r) => r.devices.isNotEmpty)
                          .length,
                      'online': report.connected,
                      'offline': report.devices.length - report.connected,
                    },
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                IconButton(
                  tooltip: context.tr('Refresh rooms'),
                  onPressed: widget.onRefresh,
                  icon: const Icon(LucideIcons.refreshCw, size: 17),
                ),
                OutlinedButton.icon(
                  onPressed: report.rooms.length < 2
                      ? null
                      : () => compareRooms(
                          context,
                          report,
                          widget.hide,
                          visible.length < 2 ? report.rooms : visible,
                        ),
                  icon: const Icon(LucideIcons.columns2, size: 16),
                  label: Text(context.tr('Compare rooms')),
                ),
                FilledButton.icon(
                  onPressed: widget.onAdd,
                  icon: const Icon(LucideIcons.plus, size: 17),
                  label: Text(context.tr('Add room')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (report.rooms.isEmpty) ...[
          Panel(
            child: Column(
              children: [
                const SizedBox(height: 28),
                Icon(
                  LucideIcons.doorOpen,
                  color: theme.colorScheme.primary,
                  size: 36,
                ),
                roomGap,
                Text(
                  context.tr('No rooms registered'),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr(
                    'Add a room to start monitoring. Devices can be assigned later.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ] else ...[
          LayoutBuilder(
            builder: (context, bounds) {
              final compact =
                  bounds.maxWidth <
                  700 * MediaQuery.textScalerOf(context).scale(14) / 14;
              final width =
                  (bounds.maxWidth - (compact ? 12 : 36)) / (compact ? 2 : 4);
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in <(String?, String, IconData, Color, int)>[
                    (
                      null,
                      'All rooms',
                      LucideIcons.doorOpen,
                      theme.colorScheme.primary,
                      report.rooms.length,
                    ),
                    (
                      'healthy',
                      'Healthy',
                      LucideIcons.circleCheck,
                      Condition.healthy.ink(context),
                      report.count(Condition.healthy),
                    ),
                    (
                      'warning',
                      'Warning',
                      LucideIcons.triangleAlert,
                      Condition.warning.ink(context),
                      report.count(Condition.warning),
                    ),
                    (
                      'critical',
                      'Critical',
                      LucideIcons.circleAlert,
                      Condition.critical.ink(context),
                      report.count(Condition.critical),
                    ),
                  ])
                    SizedBox(
                      width: width,
                      child: Panel(
                        key: ValueKey('count-${item.$1}'),
                        selected: filter == item.$1,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        onTap: () => setState(
                          () => filter = filter == item.$1 ? null : item.$1,
                        ),
                        child: Row(
                          children: [
                            Icon(item.$3, size: 21, color: item.$4),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                context.tr(item.$2),
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            Text(
                              '${item.$5}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontSize: 24,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: MediaQuery.sizeOf(context).width < 880 ? 260 : 320,
                child: TextField(
                  controller: search,
                  key: const ValueKey('room-search'),
                  onChanged: (_) => setState(() {}),
                  style: theme.textTheme.bodyMedium,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.tr('Search rooms'),
                    filled: true,
                    fillColor: theme.colorScheme.surface,
                    prefixIcon: const Icon(LucideIcons.search, size: 17),
                    prefixIconConstraints: const BoxConstraints(minWidth: 42),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.tr('Clear search'),
                            icon: const Icon(LucideIcons.x, size: 15),
                            onPressed: () => setState(search.clear),
                          ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceButton<String>(
                    label: options[filter] ?? context.tr('All statuses'),
                    hint: context.tr('Filter rooms'),
                    icon: LucideIcons.listFilter,
                    choices: options,
                    selected: filter,
                    all: context.tr('All statuses'),
                    onSelect: (v) => setState(() => filter = v),
                  ),
                  ChoiceButton<_Sort>(
                    label: sorts[order]!,
                    hint: context.tr('Sort rooms'),
                    icon: LucideIcons.arrowDownWideNarrow,
                    choices: sorts,
                    selected: order,
                    onSelect: (v) => setState(() => order = v!),
                  ),
                ],
              ),
            ],
          ),
          roomGap,
          if (visible.isEmpty)
            Panel(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(context.tr('No matching rooms')),
                  TextButton(
                    onPressed: () => setState(() {
                      filter = null;
                      search.clear();
                    }),
                    child: Text(context.tr('Clear filters')),
                  ),
                ],
              ),
            )
          else
            RoomGrid([
              for (final room in visible)
                _RoomCard(
                  room,
                  widget.directory?.entries[room.id],
                  report,
                  widget.hide,
                  () => scope.open(room.id),
                ),
            ]),
        ],
        if (report.snapshot.unassigned.isNotEmpty) ...[
          roomGap,
          Panel(
            child: ExpansionTile(
              key: const PageStorageKey('room_browser-expanded'),
              tilePadding: EdgeInsets.zero,
              title: Text(
                context.tr('Unassigned devices ({0})', {
                  '0': report.snapshot.unassigned.length,
                }),
                style: theme.textTheme.titleMedium,
              ),
              children: [
                RoomGrid([
                  for (final d in report.snapshot.unassigned)
                    DeviceInfo(d, report.now),
                ]),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard(this.room, this.info, this.report, this.hide, this.open);
  final Room room;
  final RoomInfo? info;
  final OverviewReport report;
  final bool hide;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final alerts = report.alertsFor(room);
    final last = room.lastMeasurement;
    final offline = room.devices.length - room.onlineAt(report.now);
    final status = report.status(room);
    return Panel(
      key: ValueKey('card-${room.id}'),
      onTap: open,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: RoomIdentity(room, info)),
              const SizedBox(width: 6),
              StatusBadge(status),
            ],
          ),
          const SizedBox(height: 20),
          if (room.devices.isEmpty)
            SizedBox(
              height: 94,
              child: Center(
                child: Text(
                  context.tr('No devices assigned'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            )
          else
            RoomGrid(
              [
                for (final metric in Metric.values)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(metric.icon, size: 15, color: metric.color),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              context.tr(metric.label),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Builder(
                        builder: (context) {
                          final value = room.value(metric, report.now);
                          final severity = value == null
                              ? Condition.unknown
                              : room.evaluate(metric, value);
                          final accent =
                              severity == Condition.warning ||
                              severity == Condition.critical;
                          return Text(
                            metricText(
                              context,
                              report,
                              room,
                              metric,
                              hidden: hide,
                            ),
                            style: value == null || hide
                                ? theme.textTheme.bodyMedium
                                : theme.textTheme.titleMedium?.copyWith(
                                    fontSize: 18,
                                    color: accent
                                        ? severity.ink(context)
                                        : null,
                                  ),
                          );
                        },
                      ),
                    ],
                  ),
              ],
              minimum: 96,
              maxColumns: 2,
            ),
          const Divider(height: 28),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Tooltip(
                message: context.tr('{0} offline', {'0': offline}),
                child: _Note(
                  LucideIcons.cpu,
                  deviceStatus(context, room, report.now),
                  offline > 0 ? Condition.warning : null,
                ),
              ),
              if (alerts.isNotEmpty)
                Tooltip(
                  message: alerts
                      .map((a) => context.tr(a.description))
                      .join('\n'),
                  child: _Note(LucideIcons.bell, '${alerts.length}', status),
                ),
              Tooltip(
                message: last == null
                    ? context.tr('Never')
                    : context.display.timestamp(last),
                child: _Note(
                  LucideIcons.clock3,
                  last == null
                      ? context.tr('Never')
                      : context.display.clock(last),
                  null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.label, this.state);
  final IconData icon;
  final String label;
  final Condition? state;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 14,
        color: state?.ink(context) ?? Theme.of(context).colorScheme.outline,
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: state?.ink(context)),
        ),
      ),
    ],
  );
}
