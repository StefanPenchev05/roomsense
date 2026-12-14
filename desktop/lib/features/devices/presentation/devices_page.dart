import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/rooms/presentation/room_scope.dart';
import 'package:roomsense/features/rooms/presentation/widgets/simulation_notice.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction, feedback, gap;
import 'package:roomsense/features/system_health/presentation/health_controller.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../application/inventory.dart';
import 'device_details.dart';
import 'device_registration.dart';

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});
  static const title = 'IoT device management';
  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final search = TextEditingController();
  final scroll = ScrollController();
  DeviceFilter? filter;
  bool saving = false;

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh(String message) async {
    final model = OverviewScope.of(context).controller;
    await model.refresh();
    if (mounted) {
      feedback(
        context,
        model.failed
            ? 'Device saved. Refresh to see the latest inventory.'
            : message,
      );
    }
  }

  Future<void> _register() async {
    final scope = RoomScope.of(context);
    final model = OverviewScope.of(context).controller;
    await scope.resumeSimulation?.call();
    if (!mounted) return;
    if (model.failed ||
        model.report == null ||
        !model.report!.snapshot.online) {
      feedback(context, 'Couldn’t load devices.');
      return;
    }
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          DeviceRegistration(service: scope.service!, feed: model.feed),
    );
    if (!mounted || result != true) return;
    search.clear();
    setState(() => filter = null);
    if (scroll.hasClients) scroll.jumpTo(0);
    await _refresh('Device registered');
  }

  Future<void> _change(
    Device d, {
    Room? previous,
    Room? target,
    bool toggle = false,
  }) async {
    final service = RoomScope.of(context).service!;
    final feed = OverviewScope.of(context).controller.feed;
    if (saving || feed.snapshot == null) return;
    final action = toggle
        ? d.active
              ? 'Deactivate'
              : 'Reactivate'
        : 'Change room';
    final message = toggle
        ? d.active
              ? 'Stop readings from {0} and unassign it? Its history will remain available.'
              : 'Reactivate {0}? Assign a room to resume measurements.'
        : 'Move {0} from {1} to {2}? Earlier readings stay with their original room.';
    final confirmed = await confirmAction(
      context,
      toggle
          ? d.active
                ? 'Deactivate device?'
                : 'Reactivate device?'
          : 'Change device assignment?',
      context.tr(message, {
        '0': d.id,
        '1': previous?.name ?? context.tr('Unassigned'),
        '2': target?.name ?? context.tr('Unassigned'),
      }),
      action,
      destructive: toggle && d.active,
    );
    if (!mounted || !confirmed) return;
    setState(() => saving = true);
    try {
      final current = feed.snapshot;
      if (current == null ||
          feed.cached ||
          service.directory.assignments[d.id] != previous?.id) {
        feedback(context, 'Inventory changed. Refresh and try again.');
        return;
      }
      if (toggle) {
        await service.setDeviceActive(
          d.id,
          !d.active,
          observed: current.syncedAt,
        );
      } else {
        await service.assign(d.id, target?.id, observed: current.syncedAt);
      }
      if (mounted) {
        await _refresh(
          toggle
              ? d.active
                    ? 'Device deactivated'
                    : 'Device reactivated'
              : 'Device assignment saved',
        );
      }
    } catch (e) {
      if (mounted) {
        feedback(
          context,
          e is AccessFailure
              ? e.message
              : 'Couldn’t save device changes. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = OverviewScope.of(context);
    final feed = source.controller.feed;
    final scope = RoomScope.of(context);
    final alerts = AlertScope.of(context);
    final theme = Theme.of(context);
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xfff6f8fc),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1496),
            child: ListenableBuilder(
              listenable: feed,
              builder: (context, _) {
                final data = feed.snapshot;
                final cached = feed.cached;
                final hide = cached && !context.prefs.get(Pref.showCached);
                final editable =
                    scope.service != null &&
                    !cached &&
                    data != null &&
                    data.timestamps.isNotEmpty;
                final manage = context.can(Permission.manageDevices);
                final assign = context.can(Permission.assign);
                final inventory = data == null
                    ? null
                    : Inventory(
                        data,
                        feed.observedAt,
                        cached: cached,
                        registered:
                            scope.service?.directory.registrations.keys ??
                            const [],
                      );
                return ListView(
                  controller: scroll,
                  padding: EdgeInsets.symmetric(
                    horizontal: MediaQuery.sizeOf(context).width > 1050
                        ? 28
                        : 16,
                    vertical: 22,
                  ),
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 10,
                      spacing: 10,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            context.tr(DevicesPage.title),
                            style: theme.textTheme.headlineMedium,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (context.can(Permission.health))
                              TextButton.icon(
                                icon: const Icon(
                                  LucideIcons.activity,
                                  size: 16,
                                ),
                                onPressed: () {
                                  HealthScope.of(context)
                                      .inspect(Component.fleet);
                                  source.open(OverviewDestination.health);
                                },
                                label: Text(context.tr('Device health')),
                              ),
                            IconButton.outlined(
                              tooltip: context.tr('Refresh devices'),
                              onPressed: saving || feed.loading
                                  ? null
                                  : source.refresh,
                              icon: Icon(
                                LucideIcons.refreshCw,
                                size: 16,
                                semanticLabel: context.tr('Refresh devices'),
                              ),
                            ),
                            if (manage && scope.service != null)
                              FilledButton.icon(
                                onPressed: editable && !saving && !feed.loading
                                    ? _register
                                    : null,
                                icon: const Icon(LucideIcons.plus, size: 17),
                                label: Text(context.tr('Register device')),
                              ),
                          ],
                        ),
                      ],
                    ),
                    gap,
                    if (cached) ...[
                      Panel(
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              context.tr(
                                data == null
                                    ? 'Couldn’t load devices.'
                                    : hide
                                    ? 'Device inventory unavailable'
                                    : 'Showing the last device inventory. Changes are unavailable.',
                              ),
                            ),
                            TextButton(
                              onPressed: feed.loading ? null : source.refresh,
                              child: Text(context.tr('Retry')),
                            ),
                          ],
                        ),
                      ),
                      gap,
                    ],
                    if (scope.resumeSimulation != null) ...[
                      const SimulationNotice(),
                      gap,
                    ],
                    if (scope.service?.recovered == true) ...[
                      Panel(
                        child: Text(
                          context.tr(
                            'Saved rooms could not be read. Showing the simulated defaults.',
                          ),
                        ),
                      ),
                      gap,
                    ],
                    if (saving)
                      Semantics(
                        liveRegion: true,
                        child: Text(context.tr('Saving…')),
                      ),
                    if (feed.initialLoading)
                      const Skeleton(
                        'Loading devices…',
                        child: Panel(
                          child: SkeletonRows(
                            count: 7,
                            icons: true,
                            rowHeight: 72,
                          ),
                        ),
                      )
                    else if (data != null && !hide && inventory != null)
                      if (inventory.entries.isEmpty)
                        Panel(child: Text(context.tr('No registered devices')))
                      else ...[
                        _filters(context, inventory, data, alerts),
                        gap,
                        _rows(
                          context,
                          inventory,
                          data,
                          alerts,
                          editable && assign,
                          editable && manage,
                        ),
                      ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters(
    BuildContext context,
    Inventory inventory,
    Snapshot data,
    AlertScope alerts,
  ) {
    final theme = Theme.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 300,
                child: TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  style: theme.textTheme.bodyMedium,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.tr('Search devices'),
                    prefixIcon: const Icon(LucideIcons.search, size: 17),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.tr('Clear search'),
                            icon: Icon(
                              LucideIcons.x,
                              size: 16,
                              semanticLabel: context.tr('Clear search'),
                            ),
                            onPressed: () => setState(search.clear),
                          ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceButton<DeviceFilter>(
                    label: context.tr(filter?.label ?? 'All devices'),
                    hint: context.tr('Filter devices'),
                    icon: LucideIcons.listFilter,
                    choices: {
                      for (final f in DeviceFilter.values)
                        f: context.tr(f.label),
                    },
                    all: context.tr('All devices'),
                    selected: filter,
                    onSelect: (v) => setState(() => filter = v),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(LucideIcons.bell, size: 16),
                    onPressed: () => alerts.open(
                      const AlertRequest(category: AlertCategory.device),
                    ),
                    label: Text(context.tr('Device alerts')),
                  ),
                ],
              ),
            ],
          ),
          gap,
          Text(
            context.tr(
              '{0} devices · {1} online · {2} unassigned · {3} inactive',
              {
                '0': inventory.entries.length,
                '1': inventory.online,
                '2': data.unassigned.length,
                '3': data.inactive.length,
              },
            ),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _rows(
    BuildContext context,
    Inventory inventory,
    Snapshot data,
    AlertScope alerts,
    bool assign,
    bool manage,
  ) {
    final rows = inventory.select(filter, search.text, context.tr);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.tr('No matching devices'),
                textAlign: TextAlign.center,
              ),
            ),
          for (final (i, (:device, :room, :status)) in rows.indexed) ...[
            if (i != 0) const Divider(height: 1),
            _Row(
              device,
              status,
              room,
              data.rooms,
              inspect: () => showDevice(context, alerts, device.id),
              assign: assign && device.active
                  ? (target) => _change(device, previous: room, target: target)
                  : null,
              toggle: manage && (room == null || assign)
                  ? () => _change(device, previous: room, toggle: true)
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
    this.device,
    this.status,
    this.room,
    this.rooms, {
    required this.inspect,
    required this.assign,
    required this.toggle,
  });
  final Device device;
  final LinkState status;
  final Room? room;
  final List<Room> rooms;
  final VoidCallback inspect;
  final VoidCallback? toggle;
  final ValueChanged<Room?>? assign;
  @override
  Widget build(BuildContext context) {
    final d = device;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = switch (status) {
      LinkState.online => Condition.healthy.ink(context),
      LinkState.offline || LinkState.silent => Condition.warning.ink(context),
      _ => colors.onSurfaceVariant,
    };
    final name = Row(
      children: [
        Icon(
          d.metrics.isEmpty ? LucideIcons.router : LucideIcons.cpu,
          size: 19,
          color: colors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${d.id} · ${context.tr(d.name)}',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                d.metrics.isEmpty
                    ? context.tr('No sensor channels')
                    : d.metrics.map((m) => context.tr(m.label)).join(' · '),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
    final state = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              status == LinkState.online
                  ? LucideIcons.wifi
                  : status == LinkState.inactive
                  ? LucideIcons.power
                  : LucideIcons.wifiOff,
              size: 15,
              color: color,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                context.tr(status.label),
                style: theme.textTheme.titleSmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Tooltip(
          message: context.display.timestamp(d.lastSeen),
          child: Text(
            context.tr('Last contact · {0}', {
              '0': context.display.clock(d.lastSeen, seconds: true),
            }),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
    final owner = assign == null
        ? Text(
            room?.name ?? context.tr('Unassigned'),
            style: theme.textTheme.bodyMedium,
          )
        : ChoiceButton<Room>(
            key: ValueKey('assign-${d.id}'),
            label: room?.name ?? context.tr('Unassigned'),
            hint: context.tr('Change room'),
            icon: LucideIcons.doorOpen,
            choices: {for (final r in rooms) r: r.name},
            all: context.tr('Unassigned'),
            selected: room,
            onSelect: (r) {
              if (r != room) assign!(r);
            },
          );
    final powerLabel = context.tr(
      d.active ? 'Deactivate device' : 'Reactivate device',
    );
    final actions = Wrap(
      spacing: 4,
      children: [
        if (toggle != null)
          IconButton(
            key: ValueKey('power-${d.id}'),
            tooltip: powerLabel,
            onPressed: toggle,
            icon: Icon(
              LucideIcons.power,
              semanticLabel: '$powerLabel · ${d.id}',
              size: 17,
              color: d.active ? colors.onSurfaceVariant : colors.primary,
            ),
          ),
        IconButton(
          tooltip: context.tr('Device details'),
          onPressed: inspect,
          icon: Icon(
            LucideIcons.chevronRight,
            size: 16,
            semanticLabel: "${context.tr('Device details')} · ${d.id}",
          ),
        ),
      ],
    );
    return InkWell(
      key: ValueKey('device-${d.id}'),
      onTap: inspect,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        child: LayoutBuilder(
          builder: (context, b) =>
              b.maxWidth >= 790 * MediaQuery.textScalerOf(context).scale(1)
              ? Row(
                  children: [
                    Expanded(flex: 4, child: name),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: state),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: owner,
                      ),
                    ),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    name,
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [state, owner, actions],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
