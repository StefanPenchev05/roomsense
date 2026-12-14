import 'package:roomsense/features/telemetry/domain/environment.dart';

enum ServiceState {
  operational('Operational'),
  degraded('Degraded'),
  unavailable('Unavailable'),
  unknown('Unknown');

  const ServiceState(this.label);
  final String label;
}

enum Component {
  server('Raspberry Pi 4', 'Check the server power and local connection.'),
  backend(
    'Rust backend',
    'Compare process liveness with readiness and check dependencies.',
  ),
  api('Axum HTTP API', 'Check backend readiness and API response times.'),
  gateway('HTTP gateway', 'Compare incoming and accepted submissions.'),
  broker(
    'Mosquitto MQTT',
    'Check broker connectivity and publication failures.',
  ),
  worker(
    'Ingestion worker',
    'Compare published and persisted readings and inspect the queue.',
  ),
  database('PostgreSQL', 'Check pool usage, query latency and free storage.'),
  tunnel(
    'Cloudflare Tunnel',
    'Compare the remote route with local API availability.',
  ),
  fleet(
    'Arduino devices',
    'Inspect the affected devices and the time of their last contact.',
  );

  const Component(this.label, this.hint);
  final String label, hint;
}

enum Indicator {
  cpu('CPU usage', '%', Component.server, 90),
  memory('Memory usage', '%', Component.server, 90),
  storage('Storage usage', '%', Component.server, 90),
  temperature('CPU temperature', '°C', Component.server, 80),
  response('API response time', 'ms', Component.api, 1000),
  latency('Network latency', 'ms', Component.tunnel, 250),
  incoming('Incoming submissions', '/min', Component.gateway),
  accepted('Accepted submissions', '/min', Component.gateway),
  published('MQTT publications', '/min', Component.broker),
  persisted('Persisted measurements', '/min', Component.worker),
  query('Query time', 'ms', Component.database);

  const Indicator(this.label, this.unit, this.component, [this.warning]);
  final String label, unit;
  final Component component;
  final double? warning;
}

extension FaultSource on SystemFault {
  Component get component => switch (this) {
    SystemFault.backend || SystemFault.readiness => Component.backend,
    SystemFault.latency => Component.api,
    SystemFault.database => Component.database,
    SystemFault.broker => Component.broker,
    SystemFault.worker => Component.worker,
    SystemFault.tunnel => Component.tunnel,
    _ => Component.server,
  };
}

/// Only presentation-safe, typed observations cross this boundary. There is
/// no connection string, request body or arbitrary log text in a report.
class HealthPoint {
  const HealthPoint(this.time, this.states, this.values);
  final DateTime time;
  final Map<Component, ServiceState> states;
  final Map<Indicator, double> values;
  ServiceState state(Component c) => states[c] ?? ServiceState.unknown;
  double? operator [](Indicator i) => values[i];
  int count(ServiceState state) =>
      Component.values.where((c) => this.state(c) == state).length;
  ServiceState get overall {
    if (count(ServiceState.unavailable) > 0) return ServiceState.unavailable;
    if (count(ServiceState.degraded) > 0) return ServiceState.degraded;
    if (count(ServiceState.unknown) > 0) return ServiceState.unknown;
    return ServiceState.operational;
  }
}

enum LinkState {
  online('Online'),
  offline('Offline'),
  unknown('Unknown'),
  inactive('Deactivated'),
  silent('No response');

  const LinkState(this.label);
  final String label;
}

typedef DeviceCheck = ({
  Device device,
  LinkState link,
  int failed,
  int outdated,
  int missing,
  DateTime? lastSubmission,
});

class Fleet {
  const Fleet(this.devices);
  final List<DeviceCheck> devices;
  int count(LinkState state) => devices.where((d) => d.link == state).length;
  int get failed => devices.fold(0, (total, d) => total + d.failed);
  int get outdated => devices.where((d) => d.outdated > 0).length;
  int get missing => devices.fold(0, (total, d) => total + d.missing);
  double? get reliability {
    final total =
        devices.length - count(LinkState.inactive) - count(LinkState.unknown);
    return total == 0 ? null : 100 * count(LinkState.online) / total;
  }

  ServiceState get state => reliability == null
      ? ServiceState.unknown
      : reliability == 0
      ? ServiceState.unavailable
      : reliability! < 100 || failed + missing + outdated > 0
      ? ServiceState.degraded
      : ServiceState.operational;
}

enum EventLevel {
  info('Information'),
  warning('Warning'),
  critical('Critical');

  const EventLevel(this.label);
  final String label;
}

class HealthEvent {
  const HealthEvent(
    this.time,
    this.component,
    this.level,
    this.message, {
    this.device,
  });
  final DateTime time;
  final Component component;
  final EventLevel level;
  final String message;
  final String? device;
}

class Diagnostics {
  Diagnostics(this.time, this.sample);
  final DateTime time;
  final HealthPoint sample;
  bool get passed => sample.overall == ServiceState.operational;
}

class HealthReport {
  const HealthReport({
    required this.point,
    required this.fleet,
    required this.boot,
    required this.brokerStart,
    required this.applicationStart,
    required this.faults,
    required this.rates,
    required this.lastSuccess,
    required this.backup,
    required this.backlog,
    required this.interruptions,
    required this.reconnections,
    required this.stored,
  });
  final HealthPoint point;
  final DateTime boot, applicationStart, brokerStart;
  final DateTime? backup;
  final Fleet fleet;
  final Set<SystemFault> faults;
  final Map<Component, DateTime> lastSuccess;
  final int backlog, interruptions, reconnections, stored;
  final Traffic rates;
  bool get live =>
      !faults.contains(SystemFault.server) &&
      !faults.contains(SystemFault.backend);
  bool get ready =>
      live &&
      !faults.any(
        (f) => const {
          SystemFault.readiness,
          SystemFault.database,
          SystemFault.broker,
        }.contains(f),
      );
  bool get remote => ready && !faults.contains(SystemFault.tunnel);
}

typedef Traffic = ({
  int successful,
  int failed,
  int incoming,
  int rejected,
  int accepted,
  int published,
  int consumed,
  int persisted,
  int invalid,
  int duplicates,
  int processingErrors,
  double delay,
});

/// The simulator can later be replaced by an authorised health response
/// delivered alongside the shared telemetry acquisition.
abstract interface class HealthSource {
  Iterable<HealthPoint> history(DateTime until, Snapshot snapshot);
  HealthReport observe(DateTime time, Snapshot snapshot, {required bool slow});
}
