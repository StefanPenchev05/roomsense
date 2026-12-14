import 'package:roomsense/features/telemetry/domain/environment.dart';

enum AlertCategory {
  environment('Environment'),
  device('Device'),
  infrastructure('Infrastructure');

  const AlertCategory(this.label);
  final String label;
}

enum Severity {
  info('Information'),
  warning('Warning'),
  critical('Critical');

  const Severity(this.label);
  final String label;
  Condition get condition => switch (this) {
    info => Condition.unknown,
    warning => Condition.warning,
    critical => Condition.critical,
  };
}

enum AlertType {
  threshold(
    'Threshold violations',
    AlertCategory.environment,
    Severity.warning,
  ),
  offline('Device offline', AlertCategory.device, Severity.warning),
  missing('Missing measurement', AlertCategory.device, Severity.warning),
  stale('Outdated measurement', AlertCategory.device, Severity.warning),
  failed('Sensor failure', AlertCategory.device, Severity.critical),
  invalid('Invalid measurement', AlertCategory.device, Severity.warning),
  communication(
    'Device not responding',
    AlertCategory.device,
    Severity.warning,
  ),
  server(
    'Raspberry Pi offline',
    AlertCategory.infrastructure,
    Severity.critical,
  ),
  backend(
    'Backend disconnected',
    AlertCategory.infrastructure,
    Severity.critical,
  ),
  sync('Data sync failed', AlertCategory.infrastructure, Severity.warning),
  degraded.technical(SystemFault.latency, Severity.info),
  notReady.technical(SystemFault.readiness, Severity.critical),
  database.technical(SystemFault.database, Severity.critical),
  broker.technical(SystemFault.broker, Severity.critical),
  worker.technical(SystemFault.worker, Severity.critical),
  tunnel.technical(SystemFault.tunnel, Severity.critical),
  cpu.technical(SystemFault.cpu, Severity.warning),
  memory.technical(SystemFault.memory, Severity.warning),
  storage.technical(SystemFault.storage, Severity.warning),
  heat.technical(SystemFault.heat, Severity.warning);

  const AlertType(this._label, this.category, this.level) : fault = null;
  const AlertType.technical(this.fault, this.level)
    : _label = null,
      category = AlertCategory.infrastructure;
  final SystemFault? fault;
  final String? _label;
  String get label => fault?.label ?? _label!;
  static AlertType forFault(SystemFault fault) => switch (fault) {
    SystemFault.server => server,
    SystemFault.backend => backend,
    _ => values.firstWhere((t) => t.fault == fault),
  };
  final AlertCategory category;
  final Severity level;
}

enum ResolutionReason {
  recovered('Recovered'),
  rule('Rule changed'),
  moved('Assignment ended');

  const ResolutionReason(this.label);
  final String label;
}

/// Rules choose when to report the room's existing bands, never a second set
/// of numbers. A more specific rule replaces the default for that channel.
class AlertRule {
  AlertRule(
    this.type, {
    this.metric,
    this.roomId,
    this.deviceId,
    this.enabled = true,
    Severity? severity,
    this.delay = 0,
    int? recovery,
  }) : severity = severity ?? type.level,
       recovery = recovery ?? (type == AlertType.threshold ? 30 : 0);

  final AlertType type;
  final Metric? metric;
  final String? roomId, deviceId;
  final bool enabled;
  final Severity severity;
  final int delay, recovery;
  bool get custom => roomId != null || deviceId != null;
  String get key => [type.name, metric?.name, roomId, deviceId].join('/');
  bool get valid =>
      (type == AlertType.threshold) == (metric != null) &&
      (metric == null || severity != Severity.info) &&
      (type.category != AlertCategory.infrastructure || !custom) &&
      [roomId, deviceId].whereType<String>().every(
        (s) => s.isNotEmpty && s.length <= 100 && !s.contains('/'),
      ) &&
      delay >= 0 &&
      delay <= 86400 &&
      recovery >= 0 &&
      recovery <= 86400;
  AlertRule toggle(bool value) => AlertRule(
    type,
    metric: metric,
    roomId: roomId,
    deviceId: deviceId,
    enabled: value,
    severity: severity,
    delay: delay,
    recovery: recovery,
  );

  static List<AlertRule> defaults() => [
    for (final m in Metric.values) AlertRule(AlertType.threshold, metric: m),
    for (final t in AlertType.values)
      if (t != AlertType.threshold) AlertRule(t),
  ];
}

typedef Evidence = ({DateTime time, double? value});
typedef Acknowledgement = ({String name, DateTime time});

/// Capture the original association and native-unit evidence so edits to the
/// directory, sensor assignments or limits never rewrite an earlier incident.
class Finding {
  Finding(
    this.type,
    this.since, {
    this.roomId,
    this.roomName,
    this.deviceId,
    this.deviceName,
    this.sensor,
    this.metric,
    this.value,
    this.limit,
    this.low = false,
    this.evidence = const [],
    Severity? severity,
  }) : severity = severity ?? type.level;
  final AlertType type;
  final DateTime since;
  final String? roomId, roomName, deviceId, deviceName, sensor;
  final Metric? metric;
  final double? value, limit;
  final bool low;
  final Severity severity;
  final List<Evidence> evidence;
  String get key =>
      [roomId, deviceId, sensor, metric?.name, type.name, low].join('/');
  Finding at(DateTime start, Severity level) => Finding(
    type,
    start,
    roomId: roomId,
    roomName: roomName,
    deviceId: deviceId,
    deviceName: deviceName,
    sensor: sensor,
    metric: metric,
    value: value,
    limit: limit,
    low: low,
    evidence: evidence,
    severity: level,
  );

  String get title {
    final m = metric;
    if (m == null) return type.label;
    if (type == AlertType.threshold) {
      final label = m == Metric.co2 ? 'CO₂' : m.label.toLowerCase();
      return '${low ? 'Low' : 'High'} $label';
    }
    return switch (type) {
      AlertType.missing => '${m.label} unavailable',
      AlertType.stale => '${m.label} outdated',
      AlertType.failed => '${m.label} failed',
      _ => type.label,
    };
  }
}

class AlertRecord {
  AlertRecord(
    this.id,
    this.origin,
    this.last, {
    this.occurrence = 1,
    DateTime? created,
  }) : created = created ?? origin.since,
       latest = origin;
  final DateTime created;
  final int id, occurrence;
  final Finding origin;
  Finding latest;
  DateTime last;
  DateTime? resolvingSince, resolved;
  ResolutionReason? reason;
  int observations = 1;
  final acknowledgements = <String, Acknowledgement>{};
  final changes = <({DateTime time, Severity severity})>[];
  bool get active => resolved == null;
  // Retain the highest severity for historical searches after recovery.
  Severity get severity {
    if (active) return latest.severity;
    return changes.fold(
      origin.severity,
      (level, e) => e.severity.index > level.index ? e.severity : level,
    );
  }

  Duration duration(DateTime now) => (resolved ?? now).difference(origin.since);
}

enum NoticeEvent { opened, escalated, recovered, test }

class AlertNotice {
  AlertNotice(
    this.user,
    this.time,
    this.severity,
    this.event,
    this.delivery, {
    this.recordId,
    this.testLabel,
    this.read = false,
    this.removed = false,
  });
  final String user, delivery;
  final DateTime time;
  final Severity severity;
  final NoticeEvent event;
  final int? recordId;
  final String? testLabel;
  bool read, removed;
}

class AlertBook {
  List<AlertRule> rules = AlertRule.defaults();
  final records = <AlertRecord>[];
  final notices = <AlertNotice>[];
  bool imported = false;
  Iterable<AlertRecord> get active => records.where((r) => r.active);
  AlertRecord? find(int id) =>
      id > 0 && id <= records.length ? records[id - 1] : null;
  Iterable<AlertNotice> inbox(String user) =>
      notices.reversed.where((n) => n.user == user && !n.removed);

  AlertRule ruleFor(Finding f) {
    final matches = rules.where(
      (r) =>
          r.type == f.type &&
          (r.metric == null || r.metric == f.metric) &&
          (r.roomId == null || r.roomId == f.roomId) &&
          (r.deviceId == null || r.deviceId == f.deviceId),
    );
    int rank(AlertRule r) =>
        (r.roomId == null ? 0 : 1) + (r.deviceId == null ? 0 : 2);
    return matches.reduce((a, b) => rank(a) >= rank(b) ? a : b);
  }
}

abstract interface class AlertStore {
  Future<AlertBook?> read();
  Future<void> write(AlertBook book);
}
