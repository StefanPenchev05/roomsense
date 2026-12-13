import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';

import '../../application/overview_report.dart';

class AlertsPanel extends StatelessWidget {
  const AlertsPanel({
    super.key,
    required this.alerts,
    required this.now,
    required this.onOpen,
    required this.onIncident,
  });
  final List<Incident> alerts;
  final DateTime now;
  final VoidCallback onOpen;
  final ValueChanged<Incident> onIncident;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final critical = alerts
        .where((a) => a.severity == Condition.critical)
        .length;
    final warnings = alerts.length - critical;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(
            context.tr('Active alerts ({0})', {'0': alerts.length}),
            trailing: LinkButton(context.tr('View all'), onOpen),
          ),
          if (alerts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 38),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.circleCheck,
                      size: 30,
                      color: Condition.healthy.color,
                    ),
                    const SizedBox(height: 9),
                    Text(
                      context.tr('No active alerts'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            )
          else ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final (label, condition) in [
                  (
                    context.tr('{0} critical', {'0': critical}),
                    Condition.critical,
                  ),
                  (
                    context.tr('{0} warning{1}', {
                      '0': warnings,
                      '1': warnings == 1 ? '' : 's',
                    }),
                    Condition.warning,
                  ),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Dot(condition, size: 7),
                      const SizedBox(width: 6),
                      Text(label, style: theme.textTheme.bodySmall),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 9),
            for (final alert in alerts) ...[
              if (alert != alerts.first) const Divider(),
              InkWell(
                onTap: () => onIncident(alert),
                borderRadius: BorderRadius.circular(9),
                child: IncidentRow(alert: alert, now: now),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class IncidentRow extends StatelessWidget {
  const IncidentRow({
    super.key,
    required this.alert,
    required this.now,
    this.expanded = false,
  });
  final Incident alert;
  final DateTime now;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = alert.severity;
    final ack = alert.acknowledged
        ? context.tr('Acknowledged')
        : context.tr('Unacknowledged');
    return Tooltip(
      message:
          '${context.tr(state.label)} · $ack\n${context.display.timestamp(alert.since)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: state.color.withValues(alpha: .12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                state == Condition.critical
                    ? LucideIcons.circleAlert
                    : LucideIcons.triangleAlert,
                semanticLabel: context.tr(state.label),
                size: 17,
                color: state.ink(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          context.tr(alert.description),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (!expanded) ...[
                        const SizedBox(width: 5),
                        Text(
                          age(context, alert.since, now),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${alert.room.name} · ${alert.device.id}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  if (expanded)
                    Text(
                      '${context.tr(state.label)} · ${context.display.timestamp(alert.since)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  Row(
                    children: [
                      Icon(
                        alert.acknowledged
                            ? LucideIcons.checkCheck
                            : LucideIcons.clock,
                        size: 12,
                        color: theme.colorScheme.outline,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          ack,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
