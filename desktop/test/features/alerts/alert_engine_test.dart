import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/alerts/application/alert_engine.dart';
import 'package:roomsense/features/alerts/application/alert_filter.dart';
import 'package:roomsense/features/alerts/application/detection.dart';
import 'package:roomsense/features/alerts/infrastructure/alert_store.dart';
import 'package:roomsense/features/alerts/presentation/alert_controller.dart';
import 'package:roomsense/features/settings/application/notification_policy.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

DateTime at(int seconds) =>
    DateTime(2026, 1, 1).add(Duration(seconds: seconds));
Snapshot frame(
  int seconds,
  double? value, {
  Metric metric = Metric.temperature,
  String room = 'room',
  String name = 'Greenhouse',
  bool connected = true,
  bool failed = false,
  int age = 0,
  int deviceAge = 0,
  bool server = true,
  bool backend = true,
  List<double?> before = const [],
  List<LimitRevision> limits = const [],
}) {
  final d = Device(
    'node',
    connected: connected,
    lastSeen: at(seconds - deviceAge),
    metrics: {metric},
  );
  final channel = SensorSeries(
    device: d,
    sensorId: 'probe',
    failed: failed,
    values: [...before, value],
    lastReading: at(seconds - age),
  );
  return Snapshot(
    rooms: [
      Room(
        id: room,
        name: name,
        devices: [d],
        sensors: {metric: channel},
        limits: limits,
      ),
    ],
    timestamps: [for (int i = before.length; i >= 0; i--) at(seconds - 60 * i)],
    piOnline: server,
    backendOnline: backend,
  );
}

class _BrokenStore extends MemoryAlertStore {
  bool reject = true, brokenRead = false;
  @override
  Future<AlertBook?> read() async {
    if (brokenRead) throw const FileSystemException();
    return super.read();
  }

  @override
  Future<void> write(AlertBook book) async {
    if (reject) throw const FileSystemException();
    await super.write(book);
  }
}

void main() {
  late AlertEngine engine;
  late AlertBook book;
  const defaults = Preferences();
  setUp(() {
    book = AlertBook();
    engine = AlertEngine(book);
  });
  void send(
    int time,
    Snapshot? data, {
    String user = 'alex',
    Preferences prefs = defaults,
    bool slow = false,
    bool changed = false,
  }) {
    engine.observe(
      data,
      at(time),
      user: user,
      preferences: prefs,
      slow: slow,
      failed: data == null,
      rulesChanged: changed,
    );
  }

  test('every native metric uses the correct direction, boundary and room revision', () {
    for (final (metric, value, level, limit, low) in [
      (Metric.temperature, 14.9, Severity.critical, 15, true),
      (Metric.temperature, 26.0, Severity.warning, 26, false),
      (Metric.humidity, 25.0, Severity.warning, 30, true),
      (Metric.humidity, 75.0, Severity.critical, 75, false),
      (Metric.co2, 1000.0, Severity.warning, 1000, false),
      (Metric.noise, 80.0, Severity.critical, 80, false),
    ]) {
      final f = detect(frame(0, value, metric: metric), at(0)).single;
      expect(
        (f.type, f.severity, f.limit, f.low),
        (AlertType.threshold, level, limit, low),
      );
    }
    expect(detect(frame(0, 18), at(0)), isEmpty);
    final revision = (
      since: at(5),
      overrides: <Metric, Bands>{Metric.temperature: (10, 16, 23, 25)},
    );
    expect(detect(frame(2, 24, limits: [revision]), at(2)), isEmpty);
    expect(detect(frame(5, 24, limits: [revision]), at(5)).single.limit, 23);
  });

  test('device faults have one cause and invalid readings cannot trigger threshold alerts', () {
    for (final (data, type) in [
      (frame(0, null, connected: false), AlertType.offline),
      (frame(0, null, deviceAge: 300), AlertType.communication),
      (frame(0, null), AlertType.missing),
      (frame(0, null, age: 300), AlertType.stale),
      (frame(0, 90, failed: true), AlertType.failed),
      (frame(0, double.nan), AlertType.invalid),
      (frame(0, 101, metric: Metric.humidity), AlertType.invalid),
    ]) {
      expect(detect(data, at(0)).single.type, type);
    }
  });

  test('debounces violations and recoveries, tracks recurrence and deduplicates escalation', () {
    book.rules.add(
      AlertRule(
        AlertType.threshold,
        metric: Metric.temperature,
        roomId: 'room',
        delay: 10,
        recovery: 15,
      ),
    );
    for (final t in [0, 5]) {
      send(t, frame(t, 27));
    }
    expect(book.records, isEmpty);
    send(10, frame(10, 27));
    final r = book.active.single;
    expect(r.origin.since, at(0));
    for (final t in [11, 14, 15, 20]) {
      send(t, frame(t, t == 15 ? 27 : 33));
    }
    expect(book.records, hasLength(1));
    expect(r.changes, hasLength(3));
    expect(book.inbox('alex').map((n) => n.event), [
      NoticeEvent.escalated,
      NoticeEvent.opened,
    ]);
    send(22, frame(22, 22));
    send(24, frame(24, 22), changed: true);
    expect(r.active, isTrue);
    send(25, frame(25, 27));
    expect(r.resolvingSince, isNull);
    send(26, frame(26, 22));
    send(41, frame(41, 22));
    expect(r.resolved, at(41));
    expect(r.reason, ResolutionReason.recovered);
    send(45, frame(45, 32));
    send(55, frame(55, 32));
    expect(book.active.single.occurrence, 2);
    expect(book.records, hasLength(2));
  });

  test('an outage, missing samples and sensor failure cannot prove environmental recovery', () {
    send(0, frame(0, 31));
    final incident = book.active.single;
    send(20, frame(20, 20, server: false, backend: false));
    expect(book.active.last.origin.type, AlertType.server);
    send(30, frame(30, 20, backend: false));
    expect(book.active.last.origin.type, AlertType.backend);
    send(80, null);
    expect(book.active.last.origin.type, AlertType.sync);
    send(110, frame(110, null));
    send(170, frame(170, null, failed: true));
    expect(incident.active, isTrue);
    expect(incident.resolvingSince, isNull);
    send(180, frame(180, 24), slow: true);
    expect(book.active.last.origin.type, AlertType.degraded);
    send(210, frame(210, 24));
    expect(book.active, isEmpty);
  });

  test('scoped overrides, critical minimum, muting and edits leave old evidence intact', () {
    final room = AlertRule(
      AlertType.threshold,
      metric: Metric.temperature,
      roomId: 'room',
      enabled: false,
    );
    final device = AlertRule(
      AlertType.threshold,
      metric: Metric.temperature,
      deviceId: 'node',
      severity: Severity.critical,
    );
    book.rules.add(room);
    send(0, frame(0, 33));
    expect(book.records, isEmpty);
    book.rules.add(device);
    send(1, frame(1, 29));
    expect(book.records, isEmpty);
    send(2, frame(2, 31));
    expect(book.active.single.origin.limit, 30);
    book.rules.last = device.toggle(false);
    send(2, frame(2, 31), changed: true);
    expect(book.records.single.reason, ResolutionReason.rule);
    book.rules = AlertRule.defaults();
    send(10, frame(10, 32, room: 'new'));
    send(12, frame(12, 33, room: 'studio', name: 'Studio'));
    expect(book.records[1].reason, ResolutionReason.moved);
    expect(book.records.first.origin.roomName, 'Greenhouse');
    expect(book.records.first.origin.value, 31);
    expect(book.records.first.origin.limit, 30);
  });

  test('confirmed historical runs are imported once and remain searchable by original association', () {
    final data = frame(200, 24, before: [28, 31, 27]);
    send(200, data);
    send(201, data);
    final old = book.records.single;
    expect(old.active, isFalse);
    expect(old.observations, 3);
    expect(old.resolved, at(200));
    expect(book.notices, isEmpty);
    send(205, frame(205, 32, name: 'Renamed'));
    final filter =
        AlertFilter(
            room: 'room',
            device: 'node',
            sensor: 'probe',
            metric: Metric.temperature,
            category: AlertCategory.environment,
            from: at(120),
            until: at(130),
            active: false,
          )
          ..search = 'GreenHOUSE'
          ..severity = Severity.critical
          ..acknowledged = false;
    expect(filter.apply(book.records, 'alex', at(205), (v) => v), [old]);
    filter.from = at(203);
    expect(filter.apply(book.records, 'alex', at(205), (v) => v), isEmpty);
  });

  test('suppressed and removed deliveries do not replay, another account has its own receipts', () {
    for (final setting in [
      Pref.enabled,
      Pref.quiet,
      Pref.thresholds,
      Pref.conditions,
    ]) {
      final prefs = defaults.withValue(setting, setting == Pref.quiet);
      send(1, frame(1, 31), user: setting.toString(), prefs: prefs);
      send(2, frame(2, 31), user: setting.toString());
      expect(book.inbox(setting.toString()), isEmpty);
    }
    send(
      3,
      frame(3, 31),
      user: 'sam',
      prefs: defaults.withValue(Pref.desktop, false),
    );
    final notice = book.inbox('sam').single;
    expect(notice.delivery, Delivery.inApp.name);
    notice.removed = true;
    send(5, frame(5, 31), user: 'sam');
    send(6, frame(6, 31));
    expect(book.inbox('sam'), isEmpty);
    expect(book.inbox('alex'), hasLength(1));
    expect(book.records, hasLength(1));
  });

  test('notifications respect severity, technical categories and sound', () {
    send(0, frame(0, 27), prefs: defaults.withValue(Pref.severity, 2));
    send(
      1,
      frame(1, 30),
      prefs: defaults.withValue(Pref.desktop, true).withValue(Pref.sound, true),
    );
    expect(book.inbox('alex').single.delivery, Delivery.desktopSound.name);
    send(
      2,
      frame(2, null, connected: false),
      prefs: defaults.withValue(Pref.devices, false),
    );
    send(
      3,
      frame(3, null, server: false),
      prefs: defaults.withValue(Pref.server, false),
    );
    send(4, null, prefs: defaults.withValue(Pref.health, false));
    expect(book.inbox('alex'), hasLength(1));
  });

  test('atomic file replacement restores rules, evidence, acknowledgements and read state', () async {
    final dir = await Directory.systemTemp.createTemp('roomsense-alerts');
    addTearDown(() => dir.delete(recursive: true));
    LocalAlertStore store() => LocalAlertStore(directory: () async => dir);
    final disk = store();
    expect(await disk.read(), isNull);
    send(0, frame(0, 27));
    final incident = book.active.single;
    incident.acknowledgements['alex'] = (name: 'Alex', time: at(2));
    final first = disk.write(book);
    book.rules.add(AlertRule(AlertType.offline, deviceId: 'node', delay: 45));
    book.notices.single.read = true;
    send(3, frame(3, 32));
    send(5, frame(5, 20));
    send(36, frame(36, 20));
    await Future.wait([first, disk.write(book)]);
    final saved = (await store().read())!;
    expect(saved.rules.last.delay, 45);
    expect(saved.inbox('alex').last.read, isTrue);
    final r = saved.records.single;
    expect(r.acknowledgements['alex']?.time, at(2));
    expect(r.acknowledgements['sam'], isNull);
    expect(r.latest.value, 32);
    expect(r.origin.evidence.single.value, 27);
    expect(r.changes.single.severity, Severity.critical);
    expect(r.resolved, at(36));
    expect(r.reason, ResolutionReason.recovered);
    expect(encodeAlerts(saved), encodeAlerts(book));
  });

  test(
    'invalid storage, dangling references and ambiguous rules are rejected',
    () {
      send(0, frame(0, 27));
      for (final mutate in <void Function(Map)>[
        (j) => j['rules'][0]['delay'] = -1,
        (j) => j['rules'].removeLast(),
        (j) => j['rules'].add(j['rules'][0]),
        (j) => j['records'][0]['count'] = 0,
        (j) => j['notices'][0]['id'] = 10,
      ]) {
        final data = jsonDecode(encodeAlerts(book)) as Map;
        mutate(data);
        expect(() => decodeAlerts(jsonEncode(data)), throwsFormatException);
      }
      expect(() => decodeAlerts('{'), throwsFormatException);
    },
  );

  test('storage failure keeps acknowledgement retryable and never resolves an active incident', () async {
    final store = _BrokenStore()..brokenRead = true;
    final feed = TelemetryFeed(SimulatedTelemetryRepository());
    final model = AlertController(
      feed,
      demoAdministrator,
      store,
      onRecordsChanged: () {},
    );
    addTearDown(() {
      model.dispose();
      feed.dispose();
    });
    await feed.refresh();
    expect(model.unavailable, isTrue);
    expect(model.pending, isFalse);
    store.brokenRead = false;
    await model.retry();
    final r = model.book.active.first;
    expect(await model.acknowledge([r.id]), isFalse);
    expect(model.unsaved, isTrue);
    expect(r.acknowledgements, isEmpty);
    store.reject = false;
    model.displayName = 'A. Morgan';
    expect(await model.acknowledge([r.id]), isTrue);
    expect(r.active, isTrue);
    expect(r.acknowledgements[model.user]?.name, 'A. Morgan');
    expect(
      await model.setRules([...model.book.rules, model.book.rules.first]),
      isFalse,
    );
  });
}
