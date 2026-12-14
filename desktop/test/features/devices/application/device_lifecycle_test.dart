import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/alerts/application/alert_engine.dart';
import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:roomsense/features/alerts/infrastructure/alert_store.dart';
import 'package:roomsense/features/analytics/application/history_csv.dart';
import 'package:roomsense/features/analytics/application/history_report.dart';
import 'package:roomsense/features/analytics/domain/history_range.dart';
import 'package:roomsense/features/analytics/infrastructure/save_history_csv.dart';
import 'package:roomsense/features/devices/domain/device_spec.dart';
import 'package:roomsense/features/monitoring/application/monitoring_report.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/rooms/infrastructure/local_room_store.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/system_health/application/assessment.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/domain/access.dart';

void main() {
  late Directory temp;
  late DateTime now;
  late SimulatedTelemetryRepository repo;
  final spec = DeviceSpec('Desk node', {Metric.temperature, Metric.noise});
  SimulatedTelemetryRepository open() => SimulatedTelemetryRepository(
    clock: () => now,
    roomStore: LocalRoomStore(directory: () async => temp),
  );
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('rs-inventory-');
    now = DateTime(2026, 12, 10, 10);
    repo = open();
    await repo.fetch();
  });
  tearDown(() => temp.delete(recursive: true));
  Future<Snapshot> poll([int seconds = 10]) {
    now = now.add(Duration(seconds: seconds));
    return repo.fetch();
  }

  test(
    'a pending registration cannot inherit another session’s rights',
    () async {
      final service = repo.management;
      service.authorize = (_) => false;
      final pending = service.register(spec, observed: now);
      service.authorize = (_) => true;
      await expectLater(pending, throwsA(AccessFailure.denied));
      expect(service.directory.registrations, isEmpty);
    },
  );

  test('silent devices agree across the room, inventory and fleet', () async {
    repo.scenario = Scenario.communication;
    final data = await poll();
    final room = data.rooms.first;
    expect(room.devices.first.linkAt(now), LinkState.silent);
    expect(room.onlineAt(now), room.devices.length - 1);
    expect(inspectFleet(data, now).count(LinkState.silent), 1);
  });

  HistoryReport history(Snapshot data, {Set<String> rooms = const {}}) =>
      HistoryReport(
        data,
        metric: Metric.temperature,
        range: const HistoryRange.rolling(Period.week),
        roomIds: rooms,
      );
  test('registration, limits, move, retirement and restart preserve readings and original alerts', () async {
    final service = repo.management;
    final lab = await service.save(
      info: const RoomInfo('Test lab', RoomKind.lab),
      devices: {},
      observed: now,
    );
    final initial = await poll();
    final id = await service.register(spec, observed: initial.syncedAt);
    final free = await poll();
    expect(free.unassigned.single.id, id);
    expect(free.unassigned.single.metrics, spec.metrics);
    await service.assign(id, lab, observed: free.syncedAt);
    final assigned = await poll();
    final first = assigned.rooms.last;
    expect(first.value(Metric.temperature, now), isNotNull);
    expect(first.current(Metric.humidity), isEmpty);
    final before = history(assigned, rooms: {lab}).readings.toList();
    expect(before.every((r) => r.time.isAfter(free.syncedAt)), isTrue);
    expect(before.last.condition, Condition.healthy);
    await service.save(
      id: lab,
      info: const RoomInfo(
        'Test lab',
        RoomKind.lab,
        overrides: {Metric.temperature: (8, 10, 12, 14)},
      ),
      devices: {id},
      observed: assigned.syncedAt,
    );
    final violation = await poll(180);
    final engine = AlertEngine(AlertBook());
    void observe(Snapshot data) => engine.observe(
      data,
      now,
      user: 'test',
      preferences: const Preferences(),
    );
    observe(violation);
    final incident = engine.book.active.singleWhere(
      (r) => r.origin.deviceId == id,
    );
    expect(incident.origin.roomId, lab);
    expect(incident.origin.limit, 14);
    expect(
      engine.book.inbox('test').any((n) => n.recordId == incident.id),
      isTrue,
    );
    final storedValue = violation.rooms.last.value(Metric.temperature, now);
    await service.assign(id, 'room-2', observed: violation.syncedAt);
    final moved = await poll();
    observe(moved);
    expect(incident.active, isFalse);
    expect(moved.rooms.last.devices, isEmpty);
    expect(moved.rooms[1].devices.any((d) => d.id == id), isTrue);
    expect(moved.rooms[1].current(Metric.temperature).length, 2);
    final observed = moved.syncedAt;
    await service.setDeviceActive(id, false, observed: observed);
    final retired = await poll();
    observe(retired);
    expect(retired.inactive.single.id, id);
    expect(retired.activeInventory.any((d) => d.id == id), isFalse);
    expect(inspectFleet(retired, now).count(LinkState.inactive), 1);
    expect(engine.book.active.where((r) => r.origin.deviceId == id), isEmpty);
    final live = MonitoringReport(
      snapshot: retired,
      now: now,
      window: Window.hour,
      roomIds: {},
      deviceId: id,
      sensorId: null,
      metrics: {},
    );
    expect(live.groups, isEmpty);
    await service.save(
      id: lab,
      info: null,
      devices: {},
      observed: retired.syncedAt,
    );
    now = now.add(const Duration(minutes: 10));
    repo = open();
    final restored = await repo.fetch();
    expect(restored.inactive.single.id, id);
    expect(restored.archivedRooms.single.id, lab);
    final rows = history(restored).readings
        .where((r) => r.trace.sensor!.device.id == id)
        .toList();
    expect(rows.every((r) => !r.time.isAfter(observed)), isTrue);
    expect(rows.last.trace.room.id, 'room-2');
    final old = rows.singleWhere((r) => r.time == violation.syncedAt);
    expect(old.trace.room.id, lab);
    expect(old.value, storedValue);
    expect(old.condition, Condition.critical);
    expect(
      rows.singleWhere((r) => r.time == assigned.syncedAt).condition,
      Condition.healthy,
    );
    final alerts = decodeAlerts(encodeAlerts(engine.book));
    expect(alerts.find(incident.id)!.origin.roomName, 'Test lab');
    await repo.management.setDeviceActive(
      id,
      true,
      observed: restored.syncedAt,
    );
    final resumed = await poll();
    expect(resumed.unassigned.single.id, id);
    expect(resumed.inventory.length, 13);
    await repo.management.assign(id, 'room-1', observed: resumed.syncedAt);
    final back = await poll();
    expect(back.rooms.first.current(Metric.noise).last.device.id, id);
    expect(
      history(back).readings.where(
        (r) =>
            r.trace.sensor!.device.id == id &&
            r.time.isAfter(observed) &&
            !r.time.isAfter(resumed.syncedAt),
      ),
      isEmpty,
    );
  });
  test('lifecycle and assignment are independently protected, with no partial edits', () async {
    final service = repo.management;
    final rights = <Permission>{};
    service.authorize = rights.contains;
    await expectLater(
      service.register(spec, observed: now),
      throwsA(AccessFailure.denied),
    );
    rights.add(Permission.manageDevices);
    await expectLater(
      service.register(spec, room: 'room-1', observed: now),
      throwsA(AccessFailure.denied),
    );
    await expectLater(
      service.register(DeviceSpec('', {}), observed: now),
      throwsFormatException,
    );
    expect(service.log.changes, isEmpty);
    final id = await service.register(spec, observed: now);
    await expectLater(
      service.assign(id, 'room-2', observed: now),
      throwsA(AccessFailure.denied),
    );
    rights
      ..clear()
      ..add(Permission.assign);
    await service.assign(id, 'room-2', observed: now);
    rights
      ..clear()
      ..add(Permission.manageDevices);
    await expectLater(
      service.setDeviceActive(id, false, observed: now),
      throwsA(AccessFailure.denied),
    );
    rights
      ..clear()
      ..add(Permission.assign);
    await expectLater(
      service.setDeviceActive(id, false, observed: now),
      throwsA(AccessFailure.denied),
    );
    await expectLater(
      service.assign(id, 'missing', observed: now),
      throwsFormatException,
    );
    expect(service.directory.assignments[id], 'room-2');
    expect(service.log.changes.length, 2);
  });
  test('legacy room log migrates on successful device write and a failed write publishes nothing', () async {
    final old = File('${temp.path}/roomsense-rooms.json');
    await old.writeAsString(
      jsonEncode({
        'version': 1,
        'origin': now.toIso8601String(),
        'changes': [],
      }),
    );
    repo = open();
    await repo.fetch();
    final block = await Directory('${old.path}.tmp').create();
    await expectLater(
      repo.management.register(spec, observed: now),
      throwsA(isA<FileSystemException>()),
    );
    expect((await poll()).inventory, hasLength(12));
    await block.delete();
    await repo.management.register(spec, observed: now);
    expect((await open().fetch()).inventory, hasLength(13));
    expect(jsonDecode(await old.readAsString())['version'], 2);
  });
  test('a multi-chunk CSV matches every selected observation including quoted fields', () async {
    final report = history(await poll());
    final output = File('${temp.path}/history.csv');
    await writeHistoryCsv(report, output);
    expect(await output.length(), greaterThan(1024 * 1024));
    expect(await output.readAsString(), historyCsv(report).join());
  });
}
