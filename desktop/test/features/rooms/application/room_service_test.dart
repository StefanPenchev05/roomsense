import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/analytics/application/history_csv.dart';
import 'package:roomsense/features/analytics/application/history_report.dart';
import 'package:roomsense/features/analytics/domain/history_range.dart';
import 'package:roomsense/features/monitoring/application/monitoring_report.dart';
import 'package:roomsense/features/overview/application/overview_report.dart';
import 'package:roomsense/features/rooms/application/room_history.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/rooms/infrastructure/local_room_store.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

HistoryReport history(Snapshot s, String id, Metric metric) => HistoryReport(
  s,
  metric: metric,
  range: const HistoryRange.rolling(Period.hour),
  roomIds: {id},
);
MonitoringReport live(Snapshot s, String id, Metric metric, {String? device}) =>
    MonitoringReport(
      snapshot: s,
      now: s.syncedAt,
      window: Window.hour,
      roomIds: {id},
      deviceId: device,
      sensorId: null,
      metrics: {metric},
    );
void main() {
  late Directory folder;
  late DateTime time;
  late SimulatedTelemetryRepository sim;
  late Snapshot initial;
  SimulatedTelemetryRepository start() => SimulatedTelemetryRepository(
    clock: () => time,
    roomStore: LocalRoomStore(directory: () async => folder),
  );
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('roomsense-rooms-');
    addTearDown(() => folder.delete(recursive: true));
    time = DateTime(2026, 3, 7, 10);
    sim = start();
    initial = await sim.fetch();
  });

  test('empty rooms, metadata, device transfers and threshold overrides survive a restart', () async {
    const settings = RoomInfo(
      'Reading room',
      RoomKind.library,
      code: 'R-5',
      description: 'Quiet study area',
      location: 'West',
      overrides: {Metric.noise: (0, 0, 34, 41)},
    );
    final id = await sim.management.save(
      info: settings,
      devices: {},
      observed: initial.syncedAt,
    );
    final empty = await sim.fetch();
    expect(empty.rooms.last.devices, isEmpty);
    expect(
      OverviewReport(empty, time).status(empty.rooms.last),
      Condition.unknown,
    );
    time = time.add(const Duration(seconds: 11));
    await sim.management.save(
      id: id,
      info: settings,
      devices: {'RS-02'},
      observed: empty.syncedAt,
    );
    time = time.add(const Duration(minutes: 10));
    final restart = start();
    final restored = await restart.fetch();
    final room = restored.rooms.last;
    expect(room.id, id);
    expect(restart.management.directory.entries[id]!.location, 'West');
    expect(
      restart.management.directory.entries[id]!.description,
      'Quiet study area',
    );
    expect(room.bands(Metric.noise), settings.overrides[Metric.noise]);
    expect(room.devices.single.id, 'RS-02');
    expect(restored.inventory.map((d) => d.id).toSet().length, 12);
    expect(restored.inventory.length, 12);
    expect(restored.rooms.first.sensors.containsKey(Metric.noise), isFalse);
    expect(room.sensors[Metric.noise]!.values.last, isNotNull);
    expect(
      history(
        restored,
        id,
        Metric.noise,
      ).readings.every((r) => r.time.isAfter(empty.syncedAt)),
      isTrue,
    );
  });

  test('multiple sensors remain individually filterable and exports keep their original room IDs after moves and removal', () async {
    const m = Metric.temperature;
    final original = initial.rooms.first.sensors[m]!.values.last;
    time = time.add(const Duration(seconds: 15));
    final moved = time;
    await sim.management.save(
      id: 'room-2',
      info: const RoomInfo('Annex', RoomKind.office),
      devices: {'RS-01', 'RS-03', 'RS-04'},
      observed: initial.syncedAt,
    );
    time = time.add(const Duration(minutes: 8));
    final shared = await sim.fetch();
    expect(live(shared, 'room-2', m).groups[m], hasLength(2));
    expect(
      live(shared, 'room-2', m, device: 'RS-01').groups[m]!.single.sensorId,
      'T-01',
    );
    final report = history(shared, 'room-2', m);
    expect(report.traces, hasLength(2));
    expect(
      report.readings
          .where((r) => r.trace.sensorId == 'T-01')
          .every((r) => !r.time.isBefore(moved)),
      isTrue,
    );
    expect(report.slots, report.readings.length);
    final old = history(shared, 'room-1', m);
    expect(old.readings.last.value, original);
    expect(old.readings.last.time, initial.syncedAt);
    expect(historyCsv(old).last, contains('"room-1","Conference A","RS-01"'));
    time = time.add(const Duration(seconds: 25));
    final removed = time;
    await sim.management.save(
      id: 'room-2',
      info: null,
      devices: {},
      observed: shared.syncedAt,
    );
    final without = await sim.fetch();
    expect(without.rooms, hasLength(5));
    expect(without.unassigned, hasLength(3));
    expect(without.archivedRooms.single.id, 'room-2');
    time = time.add(const Duration(minutes: 10));
    final newId = await sim.management.save(
      info: const RoomInfo('Annex', RoomKind.lab),
      devices: {'RS-01'},
      observed: without.syncedAt,
    );
    final restarted = await start().fetch();
    final archived = history(restarted, 'room-2', m);
    expect(archived.readings.every((r) => r.time.isBefore(removed)), isTrue);
    expect(historyCsv(archived).last, contains('"room-2","Annex"'));
    expect(newId, isNot('room-2'));
    expect(history(restarted, newId, m).readings.single.time, time);
  });

  test('each threshold revision affects all views prospectively and restores defaults', () async {
    const m = Metric.temperature;
    const id = 'room-2';
    final devices = sim.management.directory.devicesFor(id);
    final baseline = history(initial, id, m).readings.last;
    expect(baseline.condition, Condition.healthy);
    time = time.add(const Duration(seconds: 50));
    await sim.management.save(
      id: id,
      info: const RoomInfo(
        'Open Office',
        RoomKind.office,
        overrides: {m: (10, 12, 16, 19)},
      ),
      devices: devices,
      observed: initial.syncedAt,
    );
    final after = await sim.fetch();
    expect(
      OverviewReport(after, time).status(after.rooms[1]),
      Condition.critical,
    );
    expect(
      live(after, id, m).groups[m]!.single.latest.condition,
      Condition.critical,
    );
    final changed = history(after, id, m);
    expect(changed.statistics!.critical, 1);
    expect(changed.readings.last.condition, Condition.critical);
    final untouched = changed.readings.singleWhere(
      (r) => r.time == baseline.time,
    );
    expect(untouched.condition, baseline.condition);
    expect(untouched.value, baseline.value);
    final raised = time;
    time = time.add(const Duration(minutes: 5));
    await sim.management.save(
      id: id,
      info: const RoomInfo('Open Office', RoomKind.office),
      devices: devices,
      observed: after.syncedAt,
    );
    final restored = await start().fetch();
    expect(restored.rooms[1].bands(m), m.bands);
    expect(
      history(
        restored,
        id,
        m,
      ).readings.singleWhere((r) => r.time == raised).condition,
      Condition.critical,
    );
    expect(history(restored, id, m).readings.last.condition, Condition.healthy);
    expect(pastAlerts(restored, restored.rooms[1]).first.from, raised);
    expect(
      OverviewReport(restored, time).alertsFor(restored.rooms[1]),
      isEmpty,
    );
  });

  test('duplicate names, unknown hardware, unordered and non-finite bands cannot change the directory', () async {
    final before = sim.management.directory;
    for (final info in [
      const RoomInfo('', RoomKind.other),
      const RoomInfo('studio', RoomKind.other),
      const RoomInfo('New', RoomKind.office, code: 'a-101'),
      const RoomInfo(
        'A',
        RoomKind.office,
        overrides: {Metric.humidity: (20, 30, 70, 105)},
      ),
      const RoomInfo(
        'B',
        RoomKind.lab,
        overrides: {Metric.co2: (0, 0, 800, 400)},
      ),
      const RoomInfo(
        'C',
        RoomKind.lab,
        overrides: {Metric.noise: (0, 0, double.nan, 40)},
      ),
    ]) {
      await expectLater(
        sim.management.save(info: info, devices: {}, observed: time),
        throwsFormatException,
      );
    }
    await expectLater(
      sim.management.save(
        info: const RoomInfo('D', RoomKind.other),
        devices: {'fake'},
        observed: time,
      ),
      throwsFormatException,
    );
    expect(sim.management.directory, same(before));
    expect(folder.listSync(), isEmpty);
  });

  test(
    'corrupt files recover without overwriting the original on read',
    () async {
      final file = File('${folder.path}/roomsense-rooms.json');
      await file.writeAsString('{"version":1,"changes":[{}]}');
      final source = start();
      expect((await source.fetch()).rooms.length, 6);
      expect(source.management.recovered, isTrue);
      expect(await file.readAsString(), contains('changes'));
    },
  );
  test('failed writes leave the previous assignments intact', () async {
    final path = File('${folder.path}/roomsense-rooms.json.tmp');
    await Directory(path.path).create();
    await expectLater(
      sim.management.save(
        id: 'room-1',
        info: null,
        devices: {},
        observed: time,
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect((await sim.fetch()).rooms.first.devices, hasLength(2));
    expect(sim.management.saving, isFalse);
  });
  test(
    'retiring every room keeps devices and historical samples available',
    () async {
      for (final room in initial.rooms) {
        await sim.management.save(
          id: room.id,
          info: null,
          devices: {},
          observed: time,
        );
      }
      final result = await start().fetch();
      expect(result.rooms, isEmpty);
      expect(result.unassigned, hasLength(12));
      expect(result.archivedRooms, hasLength(6));
      expect(
        history(result, 'room-1', Metric.temperature).statistics,
        isNotNull,
      );
    },
  );
}
