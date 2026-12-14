/// Safe observations shared by telemetry, alerts and infrastructure reports.
/// Transport reachability is separate from the ability to store measurements.
enum SystemFault {
  server(
    'Raspberry Pi offline',
    'The RoomSense server is offline. Live readings are unavailable.',
  ),
  backend(
    'Backend disconnected',
    'The server could not connect to the backend.',
  ),
  readiness(
    'Backend not ready',
    'The process is alive but cannot serve telemetry yet.',
  ),
  database(
    'PostgreSQL unavailable',
    'The database connection failed. Messages can still reach the worker.',
  ),
  broker(
    'MQTT broker unavailable',
    'The gateway accepted submissions but could not publish them.',
  ),
  worker(
    'Ingestion worker stopped',
    'Published messages are waiting for the ingestion worker.',
  ),
  tunnel(
    'Cloudflare Tunnel interrupted',
    'The remote route is down. Local processing continues.',
  ),
  cpu('High CPU usage', 'Processor usage has reached the 90% warning level.'),
  memory(
    'High memory usage',
    'Memory usage has reached the 90% warning level.',
  ),
  storage(
    'Low available storage',
    'Less than 10% of server storage remains free.',
  ),
  heat(
    'Elevated CPU temperature',
    'The server temperature has reached the simulated warning level.',
  ),
  latency('Slow response', 'The API is taking longer than usual to respond.');

  const SystemFault(this.label, this.description);
  final String label, description;
  bool get blocksPersistence => switch (this) {
    server || backend || readiness || database || broker || worker => true,
    _ => false,
  };
  bool get interruptsSync => blocksPersistence || this == tunnel;
}

extension InfrastructureStatus on Set<SystemFault> {
  bool get processRunning =>
      !contains(SystemFault.server) && !contains(SystemFault.backend);
  bool get readyForRequests =>
      processRunning &&
      !contains(SystemFault.readiness) &&
      !contains(SystemFault.database) &&
      !contains(SystemFault.broker);
  bool get remoteReachable => readyForRequests && !contains(SystemFault.tunnel);
}
