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
        observed: model.feed.snapshot!.syncedAt,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (report == null) ...[
                    Text(
                      context.tr('Rooms'),
                      style: theme.textTheme.headlineMedium,
                    ),
                    roomGap,
                    message(
                      model.loading ? 'Loading rooms…' : 'Couldn’t load rooms.',
                      retry: !model.loading,
                    ),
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
                        onAdd: editable ? () => _edit() : null,
                        onRefresh: model.loading ? null : source.refresh,
                      )
                    else
                      RoomDetail(
                        room: selected,
                        info: directory?.entries[selected.id],
                        report: report,
                        hide: hide,
                        edit: editable ? (tab) => _edit(selected, tab) : null,
                        remove: editable && scope.resumeSimulation == null
                            ? () => _remove(selected)
                            : null,
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
