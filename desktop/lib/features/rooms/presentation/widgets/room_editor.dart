import 'package:roomsense/features/devices/presentation/device_info.dart';
import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:flutter/foundation.dart' show setEquals, mapEquals;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/widgets/setting_controls.dart'
    show confirmAction;
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../application/room_service.dart';
import '../../domain/room_directory.dart';
import 'room_common.dart';
import 'threshold_fields.dart';

class RoomEditor extends StatefulWidget {
  const RoomEditor({
    super.key,
    required this.service,
    required this.feed,
    required this.room,
    required this.initialTab,
  });
  final RoomService service;
  final TelemetryFeed feed;
  final Room? room;
  final int initialTab;
  @override
  State<RoomEditor> createState() => _RoomEditorState();
}

class _RoomEditorState extends State<RoomEditor> {
  late final directory = widget.service.directory;
  late final original =
      directory.entries[widget.room?.id] ?? const RoomInfo('', RoomKind.office);
  late final name = TextEditingController(text: original.name);
  late final code = TextEditingController(text: original.code);
  late final description = TextEditingController(text: original.description);
  late final location = TextEditingController(text: original.location);
  late RoomKind kind = original.kind;
  late final before = widget.room == null
      ? <String>{}
      : directory.devicesFor(widget.room!.id);
  late final devices = {...before};
  Map<Metric, LimitDraft>? limits;
  late int tab = widget.initialTab;
  bool saving = false, confirming = false, unassignedOnly = false;
  String? failure;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    limits ??= {
      for (final e in original.overrides.entries)
        e.key: LimitDraft(e.key, e.value, context.display),
    };
  }

  RoomInfo get draft => RoomInfo(
    name.text.trim(),
    kind,
    description: description.text.trim(),
    location: location.text.trim(),
    code: code.text.trim(),
    overrides: {for (final e in limits!.entries) e.key: e.value.bands},
  );
  bool get dirty {
    final next = draft;
    return next.name != original.name ||
        next.kind != original.kind ||
        next.code != original.code ||
        next.location != original.location ||
        next.description != original.description ||
        !setEquals(before, devices) ||
        !mapEquals(original.overrides, next.overrides);
  }

  void changed() => setState(() => failure = null);
  @override
  void dispose() {
    for (final field in [name, code, description, location]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> cancel() async {
    if (saving || confirming) return;
    confirming = true;
    final discard =
        !dirty ||
        await confirmAction(
          context,
          'Discard changes?',
          'Your unsaved room changes will be lost.',
          'Discard',
        );
    confirming = false;
    if (mounted && discard) Navigator.pop(context);
  }

  Future<void> save() async {
    if (saving || confirming) return;
    final selected = devices
        .where((d) => directory.assignments[d] != null && !before.contains(d))
        .toList();
    if (selected.isNotEmpty) {
      confirming = true;
      final move = await confirmAction(
        context,
        'Move devices?',
        context.tr(
          'Move {devices} to {room}? Earlier readings stay with their original rooms.',
          {'devices': selected.join(', '), 'room': draft.name},
        ),
        'Move devices',
      );
      confirming = false;
      if (!move || !mounted) return;
    }
    final snapshot = widget.feed.snapshot;
    if (snapshot == null || widget.feed.failed || !snapshot.online) {
      setState(
        () => failure = 'Connection interrupted. Retry after reconnecting.',
      );
      return;
    }
    setState(() => saving = true);
    try {
      final id = await widget.service.save(
        id: widget.room?.id,
        info: draft,
        devices: devices,
        observed: snapshot.timestamps.lastOrNull ?? widget.feed.observedAt,
      );
      if (mounted) Navigator.pop(context, id);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          failure =
              'Couldn’t save the room. Your edits are still here. Try again.';
        });
      }
    }
  }

  Widget field(
    String label,
    TextEditingController controller,
    int length, {
    int lines = 1,
  }) {
    return TextField(
      key: ValueKey('room-$label'),
      controller: controller,
      maxLines: lines,
      maxLength: length,
      onChanged: (_) => changed(),
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        labelText: context.tr(label),
        counterText: '',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget general() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field('Room name', name, 64),
        roomGap,
        RoomGrid(
          [
            field('Room code', code, 18),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Room type'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                ChoiceButton<RoomKind>(
                  label: context.tr(kind.label),
                  hint: context.tr('Room type'),
                  icon: kind.icon,
                  choices: {
                    for (final k in RoomKind.values) k: context.tr(k.label),
                  },
                  selected: kind,
                  onSelect: (v) {
                    kind = v!;
                    changed();
                  },
                ),
              ],
            ),
          ],
          minimum: 180,
          maxColumns: 2,
        ),
        roomGap,
        field('Location, floor or building', location, 100),
        roomGap,
        field('Description', description, 320, lines: 3),
      ],
    );
  }

  Widget assignments() {
    return ListenableBuilder(
      listenable: widget.feed,
      builder: (context, _) {
        final feed = widget.feed;
        if (feed.initialLoading) {
          return const Skeleton(
            'Loading devices…',
            child: SkeletonRows(count: 4, icons: true, rowHeight: 64),
          );
        }
        final snapshot = feed.snapshot;
        if (snapshot == null) {
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(context.tr('Couldn’t load devices.')),
              TextButton(
                onPressed: feed.refresh,
                child: Text(context.tr('Retry')),
              ),
            ],
          );
        }
        final all = snapshot.activeInventory.toList();
        int rank(Device d) => before.contains(d.id)
            ? 0
            : directory.assignments[d.id] == null
            ? 1
            : 2;
        all.sort(
          (a, b) => rank(a) == rank(b)
              ? a.id.compareTo(b.id)
              : rank(a).compareTo(rank(b)),
        );
        final list = all.where(
          (d) => !unassignedOnly || directory.assignments[d.id] == null,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(
                'Select devices for this room. Clear a selection to unassign a device.',
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                for (final v in [false, true])
                  ChoiceChip(
                    label: Text(context.tr(v ? 'Unassigned' : 'All devices')),
                    selected: unassignedOnly == v,
                    onSelected: (_) => setState(() => unassignedOnly = v),
                  ),
              ],
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(context.tr('No matching devices')),
              ),
            for (final d in list) ...[
              const Divider(height: 18),
              CheckboxListTile(
                key: ValueKey('assign-${d.id}'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: devices.contains(d.id),
                onChanged: (checked) {
                  if (checked == true) {
                    devices.add(d.id);
                  } else {
                    devices.remove(d.id);
                  }
                  changed();
                },
                title: DeviceInfo(
                  d,
                  feed.observedAt,
                  owner:
                      directory.entries[directory.assignments[d.id]]?.name ??
                      context.tr('Unassigned'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final create = widget.room == null;
    final problem = draft.validate(
      directory.active
          .where((id) => id != widget.room?.id)
          .map((id) => directory.entries[id]!),
    );
    final message = failure ?? (dirty ? problem : null);
    return PopScope<String>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) cancel();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(18),
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 750),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr(create ? 'Add room' : 'Edit room'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: saving ? null : cancel,
                    tooltip: context.tr('Close'),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (i, label) in [
                    'General',
                    'Devices',
                    'Thresholds',
                  ].indexed)
                    if (i == 0 ||
                        context.can(
                          i == 1 ? Permission.assign : Permission.thresholds,
                        ))
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() => tab = i),
                        style: TextButton.styleFrom(
                          backgroundColor: tab == i
                              ? theme.colorScheme.primaryContainer
                              : null,
                          foregroundColor: tab == i
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        child: Text(
                          i == 1
                              ? '${context.tr(label)} (${devices.length})'
                              : context.tr(label),
                        ),
                      ),
                ],
              ),
              roomGap,
              Flexible(
                child: AbsorbPointer(
                  absorbing: saving,
                  child: SingleChildScrollView(
                    key: ValueKey(tab),
                    primary: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 10,
                    ),
                    child: switch (tab) {
                      0 => general(),
                      1 => assignments(),
                      _ => ThresholdFields(limits!, changed),
                    },
                  ),
                ),
              ),
              if (message != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(message),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              roomGap,
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 6,
                children: [
                  TextButton(
                    onPressed: saving ? null : cancel,
                    child: Text(context.tr('Cancel')),
                  ),
                  FilledButton(
                    onPressed: saving || !dirty || problem != null
                        ? null
                        : save,
                    child: Text(
                      context.tr(
                        saving
                            ? 'Saving…'
                            : create
                            ? 'Create room'
                            : 'Save changes',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
