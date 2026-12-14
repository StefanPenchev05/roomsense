import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'health_controller.dart';
import 'health_widgets.dart';

class DiagnosticResults extends StatelessWidget {
  const DiagnosticResults({super.key});
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final run = model.run;
    final theme = Theme.of(context);
    return SplitPanels(
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelTitle(context.tr('Diagnostic results')),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Read-only checks use the latest simulated health report. No commands are sent.',
              ),
              style: theme.textTheme.bodyMedium,
            ),
            gap,
            if (run == null)
              Text(context.tr('Run diagnostics to check each component.'))
            else ...[
              Text(
                context.tr('Checked at {0}', {'0': stamp(context, run.time)}),
                style: theme.textTheme.titleSmall,
              ),
              Text(
                context.tr('Report time · {0}', {
                  '0': stamp(context, run.sample.time),
                }),
                style: theme.textTheme.bodySmall,
              ),
              gap,
              for (final c in Component.values) ...[
                const Divider(),
                HealthRow(
                  c.icon,
                  context.tr(c.label),
                  subtitle: context.tr(switch (run.sample.state(c)) {
                    ServiceState.operational => 'Check passed',
                    ServiceState.unknown => 'No response. Refresh health and check the upstream connection.',
                    _ => c.hint,
                  }),
                  trailing: HealthBadge(run.sample.state(c)),
                  tap: () => model.inspect(c),
                ),
              ],
            ],
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelTitle(context.tr('Diagnostic history')),
            const SizedBox(height: 10),
            if (model.log.diagnostics.isEmpty)
              Text(
                context.tr('No checks run this session'),
                style: theme.textTheme.bodyMedium,
              ),
            for (final entry in model.log.diagnostics) ...[
              HealthRow(
                entry.sample.overall.icon,
                stamp(context, entry.time),
                subtitle: context.tr('{0} of {1} checks passed', {
                  '0': entry.sample.count(ServiceState.operational),
                  '1': Component.values.length,
                }),
                color: entry.sample.overall.condition.ink(context),
                tap: () => model.showRun(entry),
                trailing: identical(entry, run)
                    ? Icon(
                        LucideIcons.check,
                        size: 16,
                        color: theme.colorScheme.primary,
                      )
                    : null,
              ),
              const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}
