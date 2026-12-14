import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/rooms/presentation/widgets/room_common.dart'
    show DeviceInfo;
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'alert_controller.dart';
import 'alert_scope.dart';
import 'alert_widgets.dart';

Future<void> showDevice(BuildContext context, AlertScope scope, String id) =>
    showDialog<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: scope.model,
        builder: (context, _) {
          final snapshot = scope.model.feed.snapshot;
          final device = snapshot?.inventory
              .where((d) => d.id == id)
              .firstOrNull;
          final room = snapshot?.rooms
              .where((r) => r.devices.contains(device))
              .firstOrNull;
          final records = scope.model.book.active.where(
            (r) => r.origin.deviceId == id,
          );
          void go(AlertTab tab) {
            Navigator.pop(context);
            scope.open(AlertRequest(tab: tab, device: id));
          }

          return AlertDialog(
            scrollable: true,
            title: Text(context.tr('Device details')),
            content: SizedBox(
              width: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (device != null)
                    DeviceInfo(
                      device,
                      owner: room?.name ?? context.tr('Unassigned'),
                    )
                  else
                    Text(context.tr('Unavailable')),
                  space,
                  Text(
                    context.tr('Active alerts ({0})', {'0': records.length}),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final r in records)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        [
                          context.tr(r.origin.title),
                          ?r.origin.sensor,
                          context.tr(r.severity.label),
                        ].join(' · '),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              if (room != null)
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    scope.room(room.id);
                  },
                  child: Text(context.tr('View room')),
                ),
              TextButton(
                onPressed: () => go(AlertTab.history),
                child: Text(context.tr('History')),
              ),
              TextButton(
                onPressed: () => go(AlertTab.active),
                child: Text(context.tr('Device alerts')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.tr('Done')),
              ),
            ],
          );
        },
      ),
    );

String _reason(Finding f) => switch (f.type) {
  AlertType.threshold =>
    f.low
        ? 'The reading fell below the room limit.'
        : 'The reading reached or exceeded the room limit.',
  AlertType.offline => 'The device disconnected from the server.',
  AlertType.communication =>
    'The connected device has not responded for at least five minutes.',
  AlertType.missing => 'The sensor did not supply a measurement.',
  AlertType.failed => 'The sensor reported a hardware fault.',
  AlertType.invalid =>
    'The reading is outside the supported measurement range.',
  AlertType.stale => 'The last sensor reading is at least five minutes old.',
  AlertType.server =>
    'The RoomSense server is offline. Live readings are unavailable.',
  AlertType.backend => 'The server could not connect to the backend.',
  AlertType.sync => 'RoomSense could not obtain a current set of measurements.',
  _ => f.type.fault!.description,
};

Future<void> showAlert(BuildContext context, AlertScope scope, int id) {
  final model = scope.model;

  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(maxWidth: 660, maxHeight: 810),
      child: StatefulBuilder(
        builder: (context, change) => ListenableBuilder(
          listenable: model,
          builder: (context, _) {
            final r = model.book.find(id);
            if (r == null || !model.visible(r)) {
              return AlertEmpty(
                'Unavailable',
                action: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.tr('Close details')),
                ),
              );
            }
            final f = r.origin;
            final m = f.metric;
            final snapshot = model.feed.snapshot;
            final room = snapshot?.historyRooms
                .where((r) => r.id == f.roomId)
                .firstOrNull;
            final device = snapshot?.inventory
                .where((d) => d.id == f.deviceId)
                .firstOrNull;
            final assigned =
                room != null &&
                !room.archived &&
                room.devices.contains(device) &&
                (m == null ||
                    room
                        .current(m)
                        .any(
                          (s) =>
                              s.device.id == f.deviceId &&
                              s.sensorId == f.sensor,
                        ));
            final ack = r.acknowledgements[model.user];
            final display = context.display;
            final theme = Theme.of(context).textTheme;
            final related = model.records.reversed.where(
              (a) =>
                  a.id != id &&
                  (a.origin.key == f.key ||
                      f.roomId != null && a.origin.roomId == f.roomId ||
                      f.deviceId != null && a.origin.deviceId == f.deviceId),
            );
            Widget pair(String label, String value) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(context.tr(label), style: theme.bodySmall),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Text(
                      value,
                      style: theme.bodyMedium,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            );
            Widget heading(String text) => Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 6),
              child: Text(context.tr(text), style: theme.titleMedium),
            );
            Widget link(String title, VoidCallback action) => OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
                action();
              },
              child: Text(context.tr(title)),
            );
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr(f.title),
                          style: theme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: context.tr('Close details'),
                        icon: const Icon(LucideIcons.x, size: 18),
                      ),
                    ],
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      key: ValueKey(id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SeverityTag(r.severity),
                              Text(
                                context.tr(f.type.category.label),
                                style: theme.labelLarge,
                              ),
                              Text(
                                context.tr(
                                  !r.active
                                      ? 'Resolved'
                                      : r.resolvingSince != null
                                      ? 'Recovering'
                                      : 'Active',
                                ),
                                style: theme.labelLarge,
                              ),
                            ],
                          ),
                          space,
                          Text(context.tr(_reason(f)), style: theme.bodyMedium),
                          if (f.type.category == AlertCategory.infrastructure)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: link('System health', scope.health),
                            ),
                          if (m != null) ...[
                            space,
                            pair('First recorded', measurement(context, f)),
                            if (f.limit != null)
                              pair(
                                'Original limit',
                                display.format(m, f.limit!),
                              ),
                            if (r.observations > 1)
                              pair(
                                'Last recorded',
                                measurement(context, r.latest),
                              ),
                          ],
                          if (f.roomId != null || f.deviceId != null) ...[
                            heading('Source'),
                            if (f.roomName != null) pair('Room', f.roomName!),
                            if (room != null && !room.archived && r.active)
                              Text(
                                context.tr(
                                  '{0} devices · {1} online · {2} offline',
                                  {
                                    '0': room.devices.length,
                                    '1': room.connected,
                                    '2': room.devices.length - room.connected,
                                  },
                                ),
                                style: theme.bodySmall,
                              ),
                            if (f.deviceId != null)
                              pair(
                                'Device',
                                [
                                  f.deviceId!,
                                  if (f.deviceName?.isNotEmpty == true)
                                    context.tr(f.deviceName!),
                                ].join(' · '),
                              ),
                            if (f.sensor != null) pair('Sensor', f.sensor!),
                            if (m != null)
                              pair('Measurement', context.tr(m.label)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (room != null && !room.archived)
                                  link(
                                    'Manage rooms',
                                    () => scope.room(room.id),
                                  ),
                                if (device != null)
                                  link(
                                    'Device details',
                                    () => showDevice(context, scope, device.id),
                                  ),
                                if (assigned)
                                  link('Live readings', () => scope.live(f)),
                                if (m != null &&
                                    room != null &&
                                    snapshot!.timestamps.isNotEmpty &&
                                    !snapshot.timestamps.first.isAfter(
                                      r.resolved ?? r.last,
                                    ) &&
                                    !snapshot.timestamps.last.isBefore(f.since))
                                  link('View period', () => scope.history(r)),
                              ],
                            ),
                          ],
                          heading('Lifecycle'),
                          if (r.created != f.since)
                            pair(
                              'Condition started',
                              display.timestamp(f.since),
                            ),
                          pair('Created', display.timestamp(r.created)),
                          pair(
                            'Initial severity',
                            context.tr(f.severity.label),
                          ),
                          for (final e in r.changes)
                            pair(e.severity.label, display.timestamp(e.time)),
                          pair('Last occurrence', display.timestamp(r.last)),
                          pair(
                            'Duration',
                            elapsed(context, r.duration(DateTime.now())),
                          ),
                          pair('Observations', '${r.observations}'),
                          pair('Occurrence', '${r.occurrence}'),
                          if (ack != null)
                            pair(
                              'Acknowledged',
                              '${ack.name} · ${display.timestamp(ack.time)}',
                            )
                          else
                            pair(
                              'Acknowledgement',
                              context.tr('Unacknowledged'),
                            ),
                          if (r.active && r.resolvingSince != null)
                            pair(
                              'Recovering',
                              display.timestamp(r.resolvingSince!),
                            ),
                          if (!r.active)
                            pair(
                              r.reason!.label,
                              display.timestamp(r.resolved!),
                            ),
                          if (m != null && r.latest.evidence.isNotEmpty) ...[
                            heading('Measurement history'),
                            for (final sample in r.latest.evidence.reversed)
                              pair(
                                display.timestamp(sample.time),
                                sample.value == null
                                    ? context.tr('Unavailable')
                                    : display.format(m, sample.value!),
                              ),
                          ],
                          if (related.isNotEmpty) ...[
                            heading('Related alerts'),
                            for (final a in related.take(4))
                              TextButton(
                                onPressed: () {
                                  change(() => id = a.id);
                                },
                                child: Text(
                                  '${context.tr(a.origin.title)} · ${association(context, a.origin)} · ${display.timestamp(a.origin.since)}',
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (model.canAcknowledge && r.active && ack == null) ...[
                    space,
                    FilledButton.icon(
                      onPressed: model.canSave
                          ? () => saveAlertChange(
                              context,
                              model.acknowledge([id]),
                            )
                          : null,
                      icon: const Icon(LucideIcons.checkCheck, size: 16),
                      label: Text(context.tr('Acknowledge')),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}
