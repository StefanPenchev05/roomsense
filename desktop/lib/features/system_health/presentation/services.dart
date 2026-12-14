import 'package:roomsense/features/devices/presentation/device_details.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_widgets.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import 'health_controller.dart';
import 'health_widgets.dart';

import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_widgets.dart'
    show elapsed;
import 'package:roomsense/shared/presentation/choice_button.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'event_log.dart';

class Services extends StatelessWidget {
  const Services({super.key});
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final report = model.log.report;
    final c = model.component;
    final state = model.state(c);
    final theme = Theme.of(context);
    final issues =
        report?.faults.where((f) => f.component == c) ?? <SystemFault>[];
    final events = model.log.events.reversed
        .where((e) => e.component == c)
        .take(5);
    final metrics = Indicator.values.where((i) => i.component == c);
    final links = switch (c) {
      Component.api => [
        Component.backend,
        Component.database,
        Component.broker,
      ],
      Component.gateway => [Component.api, Component.broker],
      Component.broker => [Component.gateway, Component.worker],
      Component.worker => [Component.broker, Component.database],
      Component.database => [Component.server, Component.worker],
      Component.backend => [
        Component.database,
        Component.broker,
        Component.worker,
      ],
      Component.tunnel => [Component.server, Component.api],
      Component.fleet => [Component.gateway],
      Component.server => [Component.backend, Component.tunnel],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  ChoiceButton<Component>(
                    label: context.tr(c.label),
                    hint: context.tr('Choose service'),
                    icon: c.icon,
                    selected: c,
                    choices: {
                      for (final x in Component.values) x: context.tr(x.label),
                    },
                    onSelect: (v) => model.inspect(v!),
                  ),
                  HealthBadge(state),
                ],
              ),
              if (state != ServiceState.operational) ...[
                gap,
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(
                      issues.firstOrNull?.description ??
                          (state == ServiceState.unknown
                              ? 'Health data unavailable'
                              : c.hint),
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
              if (report != null &&
                  c != Component.fleet &&
                  (!report.faults.contains(SystemFault.server) ||
                      c == Component.server)) ...[
                gap,
                Facts(_facts(context, c, report)),
              ],
              if (metrics.isNotEmpty) ...[
                gap,
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    for (final m in metrics)
                      TextButton.icon(
                        icon: const Icon(LucideIcons.chartLine, size: 16),
                        label: Text(context.tr(m.label)),
                        onPressed: () =>
                            model.select(HealthTab.performance, metric: m),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (report != null && c == Component.fleet) ...[
          gap,
          _FleetPanel(report.fleet),
        ],
        if (report != null &&
            !report.faults.contains(SystemFault.server) &&
            [
              Component.gateway,
              Component.broker,
              Component.worker,
              Component.database,
            ].contains(c)) ...[
          gap,
          _Pipeline(report),
        ],
        gap,
        SplitPanels(
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelTitle(context.tr('Related services')),
                for (final service in links)
                  HealthRow(
                    service.icon,
                    context.tr(service.label),
                    trailing: HealthBadge(model.state(service)),
                    tap: () => model.inspect(service),
                  ),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PanelTitle(context.tr('Recent events')),
                if (events.isEmpty) ...[
                  gap,
                  Text(
                    context.tr('No infrastructure events'),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                for (final e in events) EventRow(e),
              ],
            ),
          ),
          ratio: 5,
        ),
      ],
    );
  }
}

Map<String, String> _facts(BuildContext context, Component c, HealthReport r) {
  final p = r.point;
  final rates = r.rates;
  final total = rates.successful + rates.failed;
  final db = p.state(Component.database) != ServiceState.unavailable;
  final mqtt = p.state(Component.broker) != ServiceState.unavailable;
  final server = p.state(Component.server) != ServiceState.unavailable;
  String last(Component component) => stamp(context, r.lastSuccess[component]);
  String status(bool ok) => context.tr(ok ? 'Connected' : 'Disconnected');
  String fmt(Indicator i) => i.format(context, p[i]);
  String n(num v) => number(context, v);
  String uptime(DateTime start) => elapsed(context, p.time.difference(start));
  String tr(String s) => context.tr(s);
  String dependency(Component c) => tr(p.state(c).label);
  return switch (c) {
    Component.server => {
      'Hostname': 'roomsense-pi',
      'Hardware': 'Raspberry Pi 4 Model B',
      'Operating system': 'Raspberry Pi OS · Linux',
      'Architecture': 'ARM64',
      'Server uptime': server ? uptime(r.boot) : '—',
      'Last restart': stamp(context, r.boot),
      if (server) ...{
        'CPU usage': fmt(Indicator.cpu),
        'System load': n(p[Indicator.cpu]! * .04),
        'CPU temperature': fmt(Indicator.temperature),
        'Memory usage': '${fmt(Indicator.memory)} · 4 GB',
        'Available memory': '${n((100 - p[Indicator.memory]!) * .04)} GB',
        'Storage usage': '${fmt(Indicator.storage)} · 128 GB',
        'Available storage': '${n((100 - p[Indicator.storage]!) * 1.28)} GB',
      },
    },
    Component.backend || Component.api => {
      'Backend version': 'RoomSense 0.1.0 · Rust',
      'API version': 'Axum · v1',
      'Application uptime': r.live ? uptime(r.applicationStart) : '—',
      'Liveness': tr(r.live ? 'Running' : 'Stopped'),
      'Readiness': tr(r.ready ? 'Ready' : 'Not ready'),
      'HTTP API': dependency(Component.api),
      'API response time': fmt(Indicator.response),
      'Request throughput': '$total /min',
      'Successful requests per minute': '${rates.successful}',
      'Failed requests per minute': '${rates.failed}',
      'HTTP error rate': total == 0 ? '—' : '${n(100 * rates.failed / total)}%',
      'Last successful API request': last(Component.api),
      'PostgreSQL': dependency(Component.database),
      'Mosquitto MQTT': dependency(Component.broker),
    },
    Component.database => {
      'Database version': 'PostgreSQL 16',
      'Connection status': status(db),
      'Active connections': db ? '6 / 20' : '0 / 20',
      'Pool usage': db ? '30%' : '0%',
      'Query time': fmt(Indicator.query),
      'Database storage': db ? '${n(2.4 + r.stored * .000002)} GB' : '—',
      'Stored measurements': db ? '${r.stored}' : '—',
      'Last database operation': last(Component.database),
      'Backup': tr(r.backup == null ? 'Unknown' : 'Available'),
      'Last successful backup': stamp(context, r.backup),
    },
    Component.broker => {
      'Connection status': status(mqtt),
      'Broker uptime': mqtt ? uptime(r.brokerStart) : '—',
      'Published per minute': '${rates.published}',
      'Consumed per minute': '${rates.consumed}',
      'Publication failures per minute': '${rates.accepted - rates.published}',
      'Reconnections': '${r.reconnections}',
      'Pending measurements': '${r.backlog}',
      'Last publication': last(Component.broker),
    },
    Component.worker || Component.gateway => {
      'HTTP gateway': dependency(Component.gateway),
      'Ingestion worker': dependency(Component.worker),
      'Incoming submissions': fmt(Indicator.incoming),
      'Accepted submissions': fmt(Indicator.accepted),
      'Rejected per minute': '${rates.rejected}',
      'Invalid per minute': '${rates.invalid}',
      'Duplicates per minute': '${rates.duplicates}',
      'Persisted measurements': fmt(Indicator.persisted),
      'Processing errors per minute': '${rates.processingErrors}',
      'Processing latency': rates.persisted == 0 ? '—' : '${n(rates.delay)} ms',
      'Pending measurements': '${r.backlog}',
      'Last accepted submission': last(Component.gateway),
      'Last persisted measurement': last(Component.worker),
    },
    Component.tunnel => {
      'Cloudflare Tunnel': status(!r.faults.contains(SystemFault.tunnel)),
      'Network': status(server),
      'Remote API': tr(r.remote ? 'Available' : 'Unavailable'),
      'Network latency': fmt(Indicator.latency),
      'Tunnel interruptions': '${r.interruptions}',
      'Last remote connection': last(Component.tunnel),
      'Local API': dependency(Component.api),
    },
    Component.fleet => {},
  };
}

class _Pipeline extends StatelessWidget {
  const _Pipeline(this.report);
  final HealthReport report;
  @override
  Widget build(BuildContext context) {
    final model = HealthScope.of(context);
    final theme = Theme.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(context.tr('Telemetry pipeline')),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Each simulated submission carries one measurement. Rates are per minute.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          gap,
          HealthGrid([
            for (final i in [
              Indicator.incoming,
              Indicator.accepted,
              Indicator.published,
              Indicator.persisted,
            ])
              Material(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => model.inspect(i.component),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(i.label),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          i.format(context, report.point[i]),
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ]),
        ],
      ),
    );
  }
}

class _FleetPanel extends StatelessWidget {
  const _FleetPanel(this.fleet);
  final Fleet fleet;
  @override
  Widget build(BuildContext context) {
    final scope = AlertScope.of(context);
    final theme = Theme.of(context);
    final last =
        fleet.devices
            .map((d) => d.lastSubmission)
            .whereType<DateTime>()
            .toList()
          ..sort();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(context.tr('Device communication')),
          gap,
          Facts({
            'Registered devices': '${fleet.devices.length}',
            for (final state in LinkState.values)
              state.label: '${fleet.count(state)}',
            'Failed sensors': '${fleet.failed}',
            'Devices with stale readings': '${fleet.outdated}',
            'Missing measurements': '${fleet.missing}',
            'Communication reliability': fleet.reliability == null
                ? '—'
                : '${number(context, fleet.reliability!)}%',
            'Latest submission': stamp(context, last.lastOrNull),
          }, columns: 4),
          gap,
          if (fleet.devices.isEmpty)
            Text(
              context.tr('No registered devices'),
              style: theme.textTheme.bodyMedium,
            ),
          for (final d in fleet.devices) ...[
            const Divider(),
            HealthRow(
              Component.fleet.icon,
              '${d.device.id} · ${context.tr(d.device.name)}',
              subtitle: [
                if (d.failed > 0) context.tr('Sensor failure'),
                if (d.outdated > 0) context.tr('Outdated measurement'),
                if (d.missing > 0) context.tr('Missing measurement'),
                context.tr('Last submission · {0}', {
                  '0': stamp(context, d.lastSubmission),
                }),
              ].join(' · '),
              trailing: Text(
                context.tr(d.link.label),
                style: theme.textTheme.labelLarge,
              ),
              tap: () => showDevice(context, scope, d.device.id),
            ),
          ],
        ],
      ),
    );
  }
}
