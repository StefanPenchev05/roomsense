import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction, feedback;

import 'room_scope.dart';
import 'widgets/room_browser.dart';
import 'widgets/room_common.dart';
import 'widgets/room_detail.dart';
import 'widgets/room_editor.dart';

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});
  static const title = 'Room management';
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  bool _removing = false;
  Future<void> _edit([Room? room, int page = 0]) async {
    final scope = RoomScope.of(context);
    final service = scope.service!;
    final overview = OverviewScope.of(context).controller;
    if (scope.resumeSimulation != null) {
      await scope.resumeSimulation!();
      if (!mounted || overview.failed) return;
    }
    final id = await showDialog<String>(
      context: context,
      builder: (_) => RoomEditor(
        service: service,
        feed: overview.feed,
        room: room,
        initialTab: page,
      ),
    );
    if (id == null || !mounted) return;
    await overview.refresh();
    if (!mounted) return;
    scope.open(id);
    feedback(context, room == null ? 'Room created' : 'Room saved');
  }

  Future<void> _remove(Room room) async {
    final scope = RoomScope.of(context);
    final model = OverviewScope.of(context).controller;
    final ok = await confirmAction(
      context,
      'Remove room?',
      context.tr(
        'Remove “{room}”? Its {count} devices will become unassigned. Devices and historical measurements will remain available.',
        {'room': room.name, 'count': room.devices.length},
      ),
      'Remove room',
    );
    if (!ok || !mounted) return;
    setState(() => _removing = true);
    try {
      await scope.service!.save(
        id: room.id,
        info: null,
        devices: {},
        observed:
            model.feed.snapshot!.timestamps.lastOrNull ?? model.feed.observedAt,
      );
      if (!mounted) return;
      if (context.prefs.get(Pref.room) == room.id) {
        context.settings.set(Pref.room, '');
      }
      await model.refresh();
      if (mounted) {
        scope.open(null);
        feedback(context, 'Room removed');
      }
    } catch (_) {
      if (mounted) feedback(context, 'Couldn’t remove the room. Try again.');
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = RoomScope.of(context);
    final source = OverviewScope.of(context);
    final model = source.controller;
    final theme = Theme.of(context);
    return SizedBox.expand(
      child: Material(
        color: theme.brightness == Brightness.dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xFFF6F8FC),
        child: ListenableBuilder(
          listenable: model,
          builder: (context, _) {
            final report = model.report;
            final cached =
                model.failed ||
                report?.snapshot.online == false ||
                report?.outdated == true;
            final hide = cached && !context.prefs.get(Pref.showCached);
            final directory = scope.service?.directory;
            final selected = report?.rooms
                .where((r) => r.id == scope.selected)
                .firstOrNull;
            final editable = scope.service != null && !cached && !_removing;
            Widget message(String text, {bool retry = false}) => Panel(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(context.tr(text), style: theme.textTheme.bodyMedium),
                  if (retry)
                    TextButton.icon(
                      onPressed: model.loading ? null : source.refresh,
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: Text(context.tr('Retry')),
                    ),
                ],
              ),
            );
            return SingleChildScrollView(
              key: PageStorageKey('room-${selected?.id ?? "list"}'),
              primary: false,
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width > 1050 ? 28 : 16,
                vertical: 22,
              ),
              child: LoadingRegion(
                loading: model.feed.initialLoading,
                label: 'Loading rooms…',
                placeholder: _RoomSkeleton(detail: scope.selected != null),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (report == null) ...[
                      Text(
                        context.tr('Rooms'),
                        style: theme.textTheme.headlineMedium,
                      ),
                      roomGap,
                      message('Couldn’t load rooms.', retry: true),
                    ] else ...[
                      if (cached) ...[
                        message(
                          hide
                              ? 'Connection interrupted. Current readings are hidden.'
                              : 'Connection interrupted. Showing last known readings.',
                          retry: true,
                        ),
                        roomGap,
                      ],
                      if (scope.resumeSimulation != null) ...[
                        Panel(
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                context.tr(
                                  'This scenario hides saved rooms or devices. Editing resumes live simulation.',
                                ),
                              ),
                              TextButton(
                                onPressed: scope.resumeSimulation,
                                child: Text(
                                  context.tr('Return to live simulation'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        roomGap,
                      ],
                      if (scope.service?.recovered == true) ...[
                        message(
                          'Saved rooms could not be read. Showing the simulated defaults.',
                        ),
                        roomGap,
                      ],
                      if (selected == null)
                        RoomBrowser(
                          report: report,
                          directory: directory,
                          hide: hide,
                          onAdd: editable && context.can(Permission.create)
                              ? () => _edit()
                              : null,
                          onRefresh: model.loading ? null : source.refresh,
                        )
                      else
                        RoomDetail(
                          room: selected,
                          info: directory?.entries[selected.id],
                          report: report,
                          hide: hide,
                          edit: editable && context.can(Permission.edit)
                              ? (tab) => _edit(selected, tab)
                              : null,
                          remove:
                              editable &&
                                  context.can(Permission.archive) &&
                                  scope.resumeSimulation == null
                              ? () => _remove(selected)
                              : null,
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RoomSkeleton extends StatelessWidget {
  const _RoomSkeleton({required this.detail});
  final bool detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBar(width: 124, height: 32),
          ),
          roomGap,
          const Panel(
            child: SkeletonRows(count: 1, icons: true, rowHeight: 60),
          ),
          roomGap,
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBar(width: 196, height: 18),
          ),
          roomGap,
          RoomGrid(
            List.filled(4, const Panel(child: SkeletonRows(count: 3))),
            minimum: 247,
            maxColumns: 4,
          ),
        ] else ...[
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
                  const SizedBox(height: 8),
                  const SkeletonBar(width: 256, height: 16),
                ],
              ),
              const Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  SkeletonBar(width: 157, height: 38, radius: 10),
                  SkeletonBar(width: 122, height: 38, radius: 10),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, bounds) {
              final compact =
                  bounds.maxWidth <
                  700 * MediaQuery.textScalerOf(context).scale(1);
              final width =
                  (bounds.maxWidth - (compact ? 12 : 36)) / (compact ? 2 : 4);
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: List.filled(
                  4,
                  SizedBox(
                    width: width,
                    child: const Panel(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(child: SkeletonBar()),
                          SizedBox(width: 12),
                          SkeletonBar(width: 22, height: 26),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          const Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 10,
            children: [
              SkeletonBar(width: 320, height: 44, radius: 10),
              SkeletonBar(width: 298, height: 40, radius: 10),
            ],
          ),
        ],
        roomGap,
        RoomGrid(
          List.filled(
            detail ? 3 : 6,
            detail
                ? const Panel(
                    child: SkeletonRows(count: 3, icons: true, rowHeight: 56),
                  )
                : const _RoomCardSkeleton(),
          ),
        ),
      ],
    );
  }
}

class _RoomCardSkeleton extends StatelessWidget {
  const _RoomCardSkeleton();

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            SkeletonBar(width: 43, height: 43, radius: 13),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 110, height: 16),
                  SizedBox(height: 8),
                  SkeletonBar(width: 86, height: 10),
                ],
              ),
            ),
            SizedBox(width: 12),
            SkeletonBar(width: 62, height: 22, radius: 12),
          ],
        ),
        const SizedBox(height: 20),
        RoomGrid(
          List.filled(
            4,
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBar(width: 82, height: 10),
                SizedBox(height: 10),
                SkeletonBar(width: 56, height: 22),
              ],
            ),
          ),
          minimum: 96,
          maxColumns: 2,
        ),
        const Divider(height: 28),
        const SkeletonBar(width: 156, height: 16),
      ],
    ),
  );
}
