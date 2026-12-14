import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';

import 'package:roomsense/shared/presentation/strings.dart';

import 'device_info.dart';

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
          final records = scope.model.records.where(
            (r) => r.active && r.origin.deviceId == id,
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
                      scope.model.feed.observedAt,
                      cached: scope.model.feed.cached,
                      owner: room?.name ?? context.tr('Unassigned'),
                    )
                  else
                    Text(context.tr('Unavailable')),
                  const SizedBox(height: 16),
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
              if (room != null && device != null && device.metrics.isNotEmpty)
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    scope.deviceReadings(room.id, device.id);
                  },
                  child: Text(context.tr('Live readings')),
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
