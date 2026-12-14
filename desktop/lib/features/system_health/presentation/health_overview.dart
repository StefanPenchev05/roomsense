import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'health_controller.dart';
import 'health_widgets.dart';

import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_detail.dart';
import 'package:roomsense/features/alerts/presentation/alert_widgets.dart'
    show SeverityStyle, association;
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'event_log.dart';
import 'performance.dart';

class HealthOverview extends StatelessWidget {
  const HealthOverview({super.key});
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final log = model.log;
    final scope = AlertScope.of(context);
    final alerts = scope.model.book.active
        .where((r) => r.origin.type.category != AlertCategory.environment)
        .toList()
        .reversed;
    final theme = Theme.of(context);

    final point = log.current;
    final overall = point?.overall ?? ServiceState.unknown;
    final history = PerformanceWindow(
      log.history,
      Period.sixHours,
      point?.time ?? DateTime.now(),
    ).samples;
    final stateColor = overall.condition.ink(context);
    Widget heading(String text, HealthTab tab) => PanelTitle(
      context.tr(text),
      trailing: LinkButton(context.tr('View all'), () => model.select(tab)),
    );
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(overall.icon, size: 23, color: stateColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.tr(switch (overall) {
                  ServiceState.operational => 'All systems operational',
                  ServiceState.degraded => 'Degraded performance',
                  ServiceState.unavailable => 'Service interruption',
                  ServiceState.unknown => 'Health status unknown',
                }),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final c in Component.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: Tooltip(
                    message:
                        '${context.tr(c.label)} · ${context.tr(model.state(c).label)}',
                    child: Container(
                      height: 7,
                      decoration: BoxDecoration(
                        color: model.state(c).condition.color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final state in ServiceState.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Dot(state.condition, size: 7),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${point?.count(state) ?? (state == ServiceState.unknown ? Component.values.length : 0)} ${context.tr(state.label)}',
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    final poll = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in {
          'Last successful health check': log.lastCheck,
          'Last successful sync': model.feed.lastSync,
        }.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 3,
                children: [
                  Text(context.tr(entry.key), style: theme.textTheme.bodySmall),
                  Text(
                    stamp(context, entry.value),
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(LucideIcons.radio, size: 14, color: theme.colorScheme.primary),
            Text(
              context.tr('Simulation mode'),
              style: theme.textTheme.bodySmall,
            ),
            Text(
              context.prefs.get(Pref.automatic)
                  ? context.tr('Every {0} seconds', {
                      '0': model.feed.interval.inSeconds,
                    })
                  : context.tr('Manual refresh'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
    Widget resource(Indicator i) {
      final cached =
          point?[i] == null &&
          log.lastResources != null &&
          context.prefs.get(Pref.showCached);
      final v = cached ? log.lastResources![i] : point?[i];
      final color = v != null && v >= i.warning!
          ? theme.colorScheme.error
          : i.color(context);
      return Panel(
        padding: inset,
        onTap: () => model.select(HealthTab.performance, metric: i),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(i.icon, size: 17, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(i.label),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Icon(
                  LucideIcons.arrowUpRight,
                  size: 14,
                  color: theme.colorScheme.outline,
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              i.format(context, v),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: v != null && v >= i.warning! ? color : null,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 32,
              child: cached
                  ? Text(
                      context.tr('Last known · {0}', {
                        '0': context.display.clock(log.lastResources!.time),
                      }),
                      style: theme.textTheme.bodySmall,
                    )
                  : v == null
                  ? Text(
                      context.tr('Unavailable'),
                      style: theme.textTheme.bodySmall,
                    )
                  : Trace(history, i),
            ),
          ],
        ),
      );
    }

    final services = Panel(
      padding: inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('Infrastructure', HealthTab.services),
          for (final c in Component.values) ...[
            if (c != Component.server) const Divider(),
            HealthRow(
              c.icon,
              context.tr(c.label),
              trailing: HealthBadge(model.state(c)),
              tap: () => model.inspect(c),
            ),
          ],
        ],
      ),
    );
    final activity = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelTitle(
                context.tr('Technical alerts ({0})', {'0': alerts.length}),
              ),
              const SizedBox(height: 8),
              if (scope.model.loading)
                Text(context.tr('Loading alerts…'))
              else if (alerts.isEmpty)
                Text(
                  context.tr('No active technical alerts'),
                  style: theme.textTheme.bodyMedium,
                ),
              for (final r in alerts.take(4))
                HealthRow(
                  r.severity.icon,
                  context.tr(r.origin.title),
                  color: r.severity.ink(context),
                  subtitle:
                      '${association(context, r.origin)} · ${context.tr(r.severity.label)}',
                  tap: () => showAlert(context, scope, r.id),
                ),
              Wrap(
                spacing: 12,
                children: [
                  for (final category in [
                    AlertCategory.infrastructure,
                    AlertCategory.device,
                  ])
                    LinkButton(
                      context.tr(
                        category == AlertCategory.device
                            ? 'Device alerts'
                            : 'Service alerts',
                      ),
                      () => scope.open(AlertRequest(category: category)),
                    ),
                ],
              ),
            ],
          ),
        ),
        gap,
        Panel(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading('Recent events', HealthTab.events),
              if (log.events.isEmpty)
                Text(
                  context.tr('No infrastructure events'),
                  style: theme.textTheme.bodyMedium,
                ),
              for (final e in log.events.reversed.take(4)) EventRow(e),
            ],
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(child: SplitPanels(summary, poll)),
        gap,
        HealthGrid([for (final i in Indicator.values.take(4)) resource(i)]),
        gap,
        SplitPanels(services, activity, ratio: 5),
      ],
    );
  }
}
