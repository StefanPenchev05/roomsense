import 'package:roomsense/features/devices/presentation/device_details.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'health_controller.dart';
import 'health_widgets.dart';

import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/shared/presentation/choice_button.dart';

class EventLog extends StatefulWidget {
  const EventLog({super.key});
  @override
  State<EventLog> createState() => _EventLogState();
}

class _EventLogState extends State<EventLog> {
  final search = TextEditingController();
  Component? component;
  EventLevel? severity;
  bool newest = true;
  int limit = 30;
  void change() {
    setState(() => limit = 30);
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final rows = selectEvents(
      model.log.events,
      tr: context.tr,
      query: search.text,
      component: component,
      severity: severity,
      newest: newest,
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(context.tr('Infrastructure events')),
          gap,
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 250,
                child: TextField(
                  controller: search,
                  onChanged: (_) => change(),
                  decoration: InputDecoration(
                    hintText: context.tr('Search events'),
                    isDense: true,
                    prefixIcon: const Icon(LucideIcons.search, size: 17),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              ChoiceButton<Component>(
                label: context.tr(component?.label ?? 'All components'),
                hint: context.tr('Component'),
                icon: LucideIcons.layers,
                choices: {
                  for (final c in Component.values) c: context.tr(c.label),
                },
                all: context.tr('All components'),
                selected: component,
                onSelect: (v) {
                  component = v;
                  change();
                },
              ),
              ChoiceButton<EventLevel>(
                label: context.tr(severity?.label ?? 'Severity'),
                hint: context.tr('Severity'),
                icon: LucideIcons.signal,
                choices: {
                  for (final c in EventLevel.values) c: context.tr(c.label),
                },
                all: context.tr('All'),
                selected: severity,
                onSelect: (v) {
                  severity = v;
                  change();
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.arrowUpDown, size: 16),
                label: Text(
                  context.tr(newest ? 'Newest first' : 'Oldest first'),
                ),
                onPressed: () {
                  newest = !newest;
                  change();
                },
              ),
              TextButton(
                onPressed: () {
                  search.clear();
                  component = null;
                  severity = null;
                  newest = true;
                  change();
                },
                child: Text(context.tr('Clear filters')),
              ),
            ],
          ),
          gap,
          if (rows.isEmpty)
            Text(
              context.tr(
                model.log.events.isEmpty
                    ? 'No infrastructure events'
                    : 'No matching events',
              ),
            ),
          for (final e in rows.take(limit)) ...[const Divider(), EventRow(e)],
          if (rows.length > limit)
            TextButton(
              onPressed: () => setState(() => limit += 30),
              child: Text(context.tr('Show more')),
            ),
        ],
      ),
    );
  }
}

class EventRow extends StatelessWidget {
  const EventRow(this.event, {super.key});
  final HealthEvent event;
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final alerts = AlertScope.of(context);
    final theme = Theme.of(context);
    final tone = switch (event.level) {
      EventLevel.critical => theme.colorScheme.error,
      EventLevel.warning => ServiceState.degraded.condition.ink(context),
      EventLevel.info => theme.colorScheme.primary,
    };
    return HealthRow(
      event.component.icon,
      context.tr(event.message),
      color: tone,
      subtitle: [
        context.tr(event.component.label),
        ?event.device,
        stamp(context, event.time),
      ].join(' · '),
      trailing: Text(
        context.tr(event.level.label),
        style: theme.textTheme.labelMedium?.copyWith(color: tone),
      ),
      tap: () {
        if (event.device != null &&
            model.feed.snapshot?.inventory.any((d) => d.id == event.device) ==
                true) {
          showDevice(context, alerts, event.device!);
        } else {
          model.inspect(event.component);
        }
      },
    );
  }
}
