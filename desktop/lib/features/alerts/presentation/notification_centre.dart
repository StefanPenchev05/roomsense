import 'package:roomsense/features/devices/presentation/device_details.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'alert_controller.dart';
import 'alert_detail.dart';
import 'alert_scope.dart';
import 'alert_widgets.dart';

class NotificationCentre extends StatefulWidget {
  const NotificationCentre({super.key});
  @override
  State<NotificationCentre> createState() => _NotificationCentreState();
}

class _NotificationCentreState extends State<NotificationCentre> {
  int limit = 25;
  @override
  Widget build(BuildContext context) {
    final scope = AlertScope.of(context);
    final model = scope.model;
    final inbox = model.inbox;
    final theme = Theme.of(context);
    Widget item(AlertNotice n) {
      final record = n.recordId == null ? null : model.book.find(n.recordId!);
      final f = record?.origin;
      final data = model.feed.snapshot;
      final label = switch (n.event) {
        NoticeEvent.test => 'Test notification',
        NoticeEvent.opened => 'New alert',
        NoticeEvent.escalated => 'Severity increased',
        NoticeEvent.recovered => 'Recovered',
      };
      final channel = switch (n.delivery) {
        'desktopSound' => 'Simulated desktop with sound',
        'desktop' => 'Simulated desktop',
        _ => 'In app',
      };
      Future<void> go(VoidCallback action) async {
        if (!n.read && model.canSave) {
          await saveAlertChange(context, model.updateNotices([n], read: true));
        }
        if (context.mounted) action();
      }

      return InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: record == null
            ? null
            : () => go(() => showAlert(context, scope, record.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 4,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!n.read)
                        Icon(
                          Icons.circle,
                          color: theme.colorScheme.primary,
                          size: 9,
                          semanticLabel: context.tr('Unread'),
                        ),
                      SeverityTag(n.severity),
                      Text(
                        context.tr(label),
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        context.display.timestamp(n.time),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  Wrap(
                    children: [
                      IconButton(
                        tooltip: context.tr(
                          n.read ? 'Mark as unread' : 'Mark as read',
                        ),
                        onPressed: model.canSave
                            ? () => saveAlertChange(
                                context,
                                model.updateNotices([n], read: !n.read),
                              )
                            : null,
                        icon: Icon(
                          n.read ? LucideIcons.mail : LucideIcons.mailOpen,
                          size: 17,
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr('Remove notification'),
                        onPressed: model.canSave
                            ? () => saveAlertChange(
                                context,
                                model.updateNotices([n], remove: true),
                              )
                            : null,
                        icon: const Icon(LucideIcons.x, size: 17),
                      ),
                    ],
                  ),
                ],
              ),
              Text(
                context.tr(f?.title ?? n.testLabel ?? 'Unavailable'),
                style: n.read
                    ? theme.textTheme.bodyLarge
                    : theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (f != null) association(context, f),
                  context.tr(channel),
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              if (f != null)
                Wrap(
                  spacing: 6,
                  children: [
                    TextButton(
                      onPressed: () =>
                          go(() => showAlert(context, scope, record!.id)),
                      child: Text(context.tr('View alert')),
                    ),
                    if (data?.rooms.any((r) => r.id == f.roomId) == true)
                      TextButton(
                        onPressed: () => go(() => scope.room(f.roomId!)),
                        child: Text(context.tr('View room')),
                      ),
                    if (data?.inventory.any((d) => d.id == f.deviceId) == true)
                      TextButton(
                        onPressed: () =>
                            go(() => showDevice(context, scope, f.deviceId!)),
                        child: Text(context.tr('Device details')),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.tr('Notification centre'),
                style: theme.textTheme.titleMedium,
              ),
              TextButton.icon(
                onPressed: model.canSave && model.unread > 0
                    ? () => saveAlertChange(
                        context,
                        model.updateNotices(inbox, read: true),
                      )
                    : null,
                icon: const Icon(LucideIcons.checkCheck, size: 16),
                label: Text(context.tr('Mark all as read')),
              ),
            ],
          ),
          if (inbox.isEmpty)
            const AlertEmpty('No notifications', icon: LucideIcons.bell)
          else ...[
            for (final n in inbox.take(limit)) ...[const Divider(), item(n)],
            if (inbox.length > limit)
              TextButton(
                onPressed: () => setState(() => limit += 25),
                child: Text(context.tr('Show more')),
              ),
          ],
        ],
      ),
    );
  }
}
