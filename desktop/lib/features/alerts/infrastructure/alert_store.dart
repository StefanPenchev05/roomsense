import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:roomsense/features/settings/application/notification_policy.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/alerts.dart';

/// The app keeps one store across session changes. A new user must wait for
/// the previous session's last atomic replacement before reading the ledger.
class LocalAlertStore implements AlertStore {
  LocalAlertStore({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;
  Future<File> _file() async =>
      File('${(await directory()).path}/roomsense-alerts.json');
  Future<void> _writes = Future.value();
  @override
  Future<AlertBook?> read() async {
    await _writes;
    final file = await _file();
    if (!await file.exists()) return null;
    return decodeAlerts(await file.readAsString());
  }

  @override
  Future<void> write(AlertBook book) {
    final json = encodeAlerts(book);
    final task = _writes.then((_) async {
      final file = await _file();
      await file.parent.create(recursive: true);
      final staging = File('${file.path}.tmp');
      await staging.writeAsString(json, flush: true);
      await staging.rename(file.path);
    });
    _writes = task.catchError((Object _) {});
    return task;
  }
}

class MemoryAlertStore implements AlertStore {
  String? _json;
  @override
  Future<AlertBook?> read() async =>
      _json == null ? null : decodeAlerts(_json!);
  @override
  Future<void> write(AlertBook book) async {
    _json = encodeAlerts(book);
  }
}

int? _stamp(DateTime? t) => t?.microsecondsSinceEpoch;
Map<String, Object?> _finding(Finding f) => {
  'type': f.type.name,
  'since': _stamp(f.since),
  'severity': f.severity.name,
  'room': f.roomId,
  'name': f.roomName,
  'device': f.deviceId,
  'node': f.deviceName,
  'sensor': f.sensor,
  'metric': f.metric?.name,
  'value': f.value,
  'limit': f.limit,
  'low': f.low,
  'evidence': [
    for (final e in f.evidence) [_stamp(e.time), e.value],
  ],
};

String encodeAlerts(AlertBook book) => jsonEncode({
  'version': 2,
  'imported': book.imported,
  'rules': [
    for (final r in book.rules)
      {
        'type': r.type.name,
        'metric': r.metric?.name,
        'room': r.roomId,
        'device': r.deviceId,
        'enabled': r.enabled,
        'severity': r.severity.name,
        'delay': r.delay,
        'recovery': r.recovery,
      },
  ],
  'records': [
    for (final r in book.records)
      {
        'id': r.id,
        'origin': _finding(r.origin),
        if (r.latest != r.origin) 'latest': _finding(r.latest),
        'last': _stamp(r.last),
        'created': _stamp(r.created),
        'occurrence': r.occurrence,
        'count': r.observations,
        'resolved': _stamp(r.resolved),
        'reason': r.reason?.name,
        'recovering': _stamp(r.resolvingSince),
        'acks': {
          for (final a in r.acknowledgements.entries)
            a.key: [a.value.name, _stamp(a.value.time)],
        },
        'changes': [
          for (final e in r.changes) [_stamp(e.time), e.severity.name],
        ],
      },
  ],
  'notices': [
    for (final n in book.notices)
      {
        'user': n.user,
        'time': _stamp(n.time),
        'level': n.severity.name,
        'id': n.recordId,
        'event': n.event.name,
        'delivery': n.delivery,
        'test': n.testLabel,
        'read': n.read,
        'removed': n.removed,
      },
  ],
});

DateTime _time(int t) => DateTime.fromMicrosecondsSinceEpoch(t);
Metric? _metric(String? name) =>
    name == null ? null : Metric.values.byName(name);
double? _number(num? v) {
  if (v != null && !v.isFinite) throw const FormatException();
  return v?.toDouble();
}

Finding _readFinding(Map j) {
  final f = Finding(
    AlertType.values.byName(j['type']),
    _time(j['since']),
    roomId: j['room'],
    roomName: j['name'],
    deviceId: j['device'],
    deviceName: j['node'],
    sensor: j['sensor'],
    metric: _metric(j['metric']),
    value: _number(j['value']),
    limit: _number(j['limit']),
    low: j['low'],
    severity: Severity.values.byName(j['severity']),
    evidence: [
      for (final v in j['evidence'] as List)
        (time: _time(v[0]), value: _number(v[1])),
    ],
  );
  if (f.evidence.length > 8 ||
      (f.roomId == null) != (f.roomName == null) ||
      (f.type == AlertType.threshold &&
          (f.metric == null ||
              f.value == null ||
              f.limit == null ||
              f.roomId == null)) ||
      (f.type.category != AlertCategory.infrastructure && f.deviceId == null)) {
    throw const FormatException();
  }
  return f;
}

AlertBook decodeAlerts(String raw) {
  try {
    final data = jsonDecode(raw) as Map;
    final version = data['version'];
    if (version != 1 && version != 2) throw const FormatException();
    final b = AlertBook()..imported = data['imported'];
    final keys = <String>{};
    b.rules = [
      for (final j in data['rules'] as List)
        AlertRule(
          AlertType.values.byName(j['type']),
          metric: _metric(j['metric']),
          roomId: j['room'],
          deviceId: j['device'],
          enabled: j['enabled'],
          severity: Severity.values.byName(j['severity']),
          delay: j['delay'],
          recovery: j['recovery'] as int,
        ),
    ];
    // A v1 alert archive predates the new service rules. Preserve edits and
    // history while supplying only the newly introduced defaults.
    if (version == 1) {
      for (final r in AlertRule.defaults()) {
        if (r.type.fault != null &&
            r.type != AlertType.degraded &&
            !b.rules.any((a) => a.key == r.key)) {
          b.rules.add(r);
        }
      }
    }
    if (b.rules.any((r) => !r.valid || !keys.add(r.key)) ||
        AlertRule.defaults().any((r) => !keys.contains(r.key))) {
      throw const FormatException();
    }
    final active = <String>{};
    for (final j in data['records'] as List) {
      final r = AlertRecord(
        j['id'],
        _readFinding(j['origin']),
        _time(j['last']),
        occurrence: j['occurrence'],
        created: j['created'] == null ? null : _time(j['created']),
      )..observations = j['count'];
      if (j['latest'] != null) r.latest = _readFinding(j['latest']);
      if (j['recovering'] != null) r.resolvingSince = _time(j['recovering']);
      if (j['resolved'] != null) {
        r.resolved = _time(j['resolved']);
        r.reason = ResolutionReason.values.byName(j['reason']);
      }
      if (r.id != b.records.length + 1 ||
          r.observations < 1 ||
          r.occurrence < 1 ||
          r.origin.key != r.latest.key ||
          r.last.isBefore(r.created) ||
          r.created.isBefore(r.origin.since) ||
          r.resolved?.isBefore(r.last) == true ||
          (r.active && !active.add(r.origin.key))) {
        throw const FormatException();
      }
      for (final a in (j['acks'] as Map).entries) {
        final time = _time(a.value[1]);
        if ((a.key as String).isEmpty ||
            (a.value[0] as String).isEmpty ||
            time.isBefore(r.origin.since)) {
          throw const FormatException();
        }
        r.acknowledgements[a.key] = (name: a.value[0] as String, time: time);
      }
      for (final e in j['changes'] as List) {
        r.changes.add((
          time: _time(e[0]),
          severity: Severity.values.byName(e[1]),
        ));
      }
      b.records.add(r);
    }
    for (final j in data['notices'] as List) {
      final n = AlertNotice(
        j['user'],
        _time(j['time']),
        Severity.values.byName(j['level']),
        NoticeEvent.values.byName(j['event']),
        Delivery.values.byName(j['delivery']).name,
        recordId: j['id'],
        testLabel: j['test'],
        read: j['read'],
        removed: j['removed'],
      );
      if (n.user.isEmpty ||
          (n.event == NoticeEvent.test
              ? !Notice.values.any((e) => e.label == n.testLabel)
              : n.recordId == null ||
                    n.recordId! < 1 ||
                    n.recordId! > b.records.length)) {
        throw const FormatException();
      }
      b.notices.add(n);
    }
    return b;
  } catch (_) {
    throw const FormatException('Invalid alert archive');
  }
}
