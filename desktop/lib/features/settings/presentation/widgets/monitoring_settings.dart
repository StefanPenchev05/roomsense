import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/shared/presentation/skeleton.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../settings_scope.dart';
import 'setting_controls.dart';

import 'package:roomsense/shared/presentation/choice_button.dart';

import '../../application/notification_policy.dart';
import '../settings_services.dart';

class MonitoringSettings extends StatelessWidget {
  const MonitoringSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final feed = SettingsServices.of(context).feed;
    const periods = {
      'hour': 'Last hour',
      'sixHours': 'Last 6 hours',
      'day': 'Last 24 hours',
      'week': 'Last 7 days',
    };
    final metrics = {for (final m in Metric.values) m.name: m.label};
    Map<int, String> seconds(Setting<int> key) => {
      for (final n in key.choices!) n: '$n s',
    };
    return Column(
      children: [
        GroupCard('Data refresh', [
          const Toggle(
            'Automatic refresh',
            Pref.automatic,
            note: 'When off, use the refresh button to request a new snapshot.',
          ),
          Pick(
            'Overview and Analytics',
            Pref.refresh,
            seconds(Pref.refresh),
            icon: LucideIcons.timer,
          ),
          Pick(
            'Live refresh interval',
            Pref.liveRefresh,
            seconds(Pref.liveRefresh),
            icon: LucideIcons.timer,
          ),
          const Toggle(
            'Show outdated readings',
            Pref.showCached,
            note: 'Keep the last snapshot visible during an outage. Recorded history remains available.',
          ),
        ]),
        gap,
        GroupCard(
          'Default views',
          [
            ListenableBuilder(
              listenable: feed,
              builder: (context, _) => feed.initialLoading
                  ? const SettingRow(
                      'Default room',
                      Skeleton(
                        'Loading rooms…',
                        child: SkeletonBar(width: 145, height: 36, radius: 9),
                      ),
                    )
                  : feed.failed && feed.snapshot == null
                  ? SettingRow('Default room', Text(context.tr('Unavailable')))
                  : Pick('Default room', Pref.room, {
                      '': 'All rooms',
                      for (final r in feed.snapshot?.rooms ?? <Room>[])
                        r.id: r.name,
                    }, icon: LucideIcons.doorOpen),
            ),
            Pick('Overview and Analytics measurement', Pref.metric, metrics),
            Pick('Live measurement', Pref.liveMetric, {
              'all': 'All measurements',
              ...metrics,
            }),
            const Pick('Overview period', Pref.overviewPeriod, periods),
            const Pick('Live period', Pref.livePeriod, {
              5: '5 min',
              15: '15 min',
              30: '30 min',
              60: '1 h',
            }),
            const Pick('Historical period', Pref.historyPeriod, periods),
          ],
          description: 'Individual views can override these choices for the current session.',
        ),
      ],
    );
  }
}

const levels = {
  0: 'All severities',
  1: 'Warning and critical',
  2: 'Critical only',
};

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});
  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  Notice event = Notice.thresholds;
  int level = 1;
  @override
  Widget build(BuildContext context) {
    final prefs = context.prefs;
    final on = prefs.get(Pref.enabled);
    const examples = {0: 'Information', 1: 'Warning', 2: 'Critical'};
    return Column(
      children: [
        GroupCard('Notification delivery', [
          const Toggle(
            'Enable notifications',
            Pref.enabled,
            note: 'Alerts are always recorded and shown in RoomSense.',
          ),
          Toggle(
            'Do Not Disturb',
            Pref.quiet,
            enabled: on,
            note: 'Silence all notification delivery until turned off.',
          ),
          Toggle('Desktop notifications', Pref.desktop, enabled: on),
          Toggle(
            'Notification sound',
            Pref.sound,
            enabled: on && prefs.get(Pref.desktop),
          ),
          const Pick('Minimum severity', Pref.severity, levels),
        ]),
        gap,
        GroupCard('Notification types', [
          for (final kind in Notice.values)
            Toggle(kind.label, kind.option, enabled: on),
        ]),
        gap,
        GroupCard(
          'Test notifications',
          [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceButton<Notice>(
                  hint: context.tr('Test event'),
                  icon: LucideIcons.bell,
                  label: context.tr(event.label),
                  choices: {
                    for (final e in Notice.values) e: context.tr(e.label),
                  },
                  selected: event,
                  onSelect: (v) => setState(() => event = v!),
                ),
                ChoiceButton<int>(
                  hint: context.tr('Test severity'),
                  icon: LucideIcons.info,
                  label: context.tr(examples[level]!),
                  choices: examples.map(
                    (key, v) => MapEntry(key, context.tr(v)),
                  ),
                  selected: level,
                  onSelect: (v) => setState(() => level = v!),
                ),
                FilledButton(
                  onPressed: () async {
                    final delivery = notificationDelivery(prefs, event, level);
                    if (delivery.index >= Delivery.inApp.index) {
                      final saved = await AlertScope.of(context).model
                          .test(event, level);
                      if (!context.mounted) return;
                      if (!saved) {
                        return feedback(
                          context,
                          'Couldn’t save changes. Try again.',
                        );
                      }
                    }
                    feedback(context, switch (delivery) {
                      Delivery.disabled =>
                        'Test blocked. Notifications are off.',
                      Delivery.quiet => 'Test muted by Do Not Disturb.',
                      Delivery.filtered =>
                        'Test excluded by event or severity filters.',
                      Delivery.inApp => 'Test delivered inside RoomSense only.',
                      Delivery.desktop =>
                        'Simulated desktop notification without sound.',
                      Delivery.desktopSound =>
                        'Simulated desktop notification with sound.',
                    });
                  },
                  child: Text(context.tr('Run test')),
                ),
              ],
            ),
          ],
          description: 'Desktop delivery and sound are simulated. No system notification will be sent.',
        ),
      ],
    );
  }
}
