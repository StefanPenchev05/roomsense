import 'dart:math' as math;

import 'package:roomsense/features/rooms/domain/classroom.dart';

import 'package:roomsense/features/rooms/application/room_service.dart';
import 'package:roomsense/features/rooms/application/room_projection.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';

import '../domain/environment.dart';

enum Scenario {
  live('Live simulation'),
  normal('Healthy building'),
  sensors('Sensor issues'),
  offline('Server offline', {SystemFault.server}),
  backend('Backend disconnected', {SystemFault.backend}),
  empty('No rooms'),
  noDevices('No devices'),
  slow('Slow connection', {SystemFault.latency}),
  failure('Request error'),
  notReady('Backend not ready', {SystemFault.readiness}),
  database('PostgreSQL unavailable', {SystemFault.database}),
  broker('MQTT broker unavailable', {SystemFault.broker}),
  worker('Ingestion worker stopped', {SystemFault.worker}),
  tunnel('Cloudflare Tunnel interrupted', {SystemFault.tunnel}),
  cpu('High CPU usage', {SystemFault.cpu}),
  memory('High memory usage', {SystemFault.memory}),
  storage('Low available storage', {SystemFault.storage}),
  heat('Elevated CPU temperature', {SystemFault.heat}),
  latency('Slow API', {SystemFault.latency}),
  communication('Device communication failure'),
  partial('Partial degradation', {
    SystemFault.cpu,
    SystemFault.memory,
    SystemFault.latency,
  }),
  restart('Simulated restart'),
  recovery('Infrastructure recovered');

  const Scenario(this.label, [this.faults = const {}]);
  final Set<SystemFault> faults;
  bool get interrupted => faults.any((f) => f.interruptsSync);
  bool get writing => !faults.any((f) => f.blocksPersistence);
  final String label;
}

class SimulatedTelemetryRepository implements TelemetryRepository {
  SimulatedTelemetryRepository({
    DateTime Function()? clock,
    RoomStore? roomStore,
  }) : _clock = clock ?? DateTime.now,
       _start = (clock ?? DateTime.now)() {
    management = RoomService(_seed, roomStore, origin: _start, clock: _clock);
  }
  late final RoomService management;
  final DateTime Function() _clock;
  DateTime _start;
  void reset() {
    if (management.log.changes.isEmpty) {
      _start = _clock();
      management.log = (origin: _start, changes: const []);
    }
    _scenarioStart = _start;
    _scenario = Scenario.live;
    _last = null;
    _restart = null;
    _gaps.clear();
    _received.clear();
  }

  // Reserved .invalid hosts let users exercise an unreachable endpoint locally.
  Uri? endpoint;
  bool _unreachable(Uri? uri) => uri?.host.endsWith('.invalid') ?? false;

  Future<String?> testConnection(String address, int seconds) async {
    if (_unreachable(Uri.parse(address))) {
      return 'Address unavailable in simulation';
    }
    if (scenario == Scenario.slow && seconds < 2) return 'Connection timed out';
    if (scenario == Scenario.failure) return 'Request failed';
    final faults = scenario.faults;
    if (!faults.remoteReachable) {
      return faults.firstWhere((f) => f.interruptsSync).label;
    }
    if (faults.contains(SystemFault.latency) && seconds <= 1) {
      return 'Connection timed out';
    }
    return null;
  }

  Scenario _scenario = Scenario.live;
  Scenario get scenario => _scenario;
  late DateTime _scenarioStart = _start;
  DateTime? _restart;
  final _gaps = <({DateTime start, DateTime end})>[];
  set scenario(Scenario value) {
    if (value == _scenario) return;
    final now = _clock();
    if (!_scenario.writing && now.isAfter(_scenarioStart)) {
      _gaps.add((start: _scenarioStart, end: now));
    }
    if (value == Scenario.restart ||
        _scenario == Scenario.offline && value != Scenario.offline) {
      _restart = now;
    }
    _scenario = value;
    _scenarioStart = now;
  }

  // Keep the actual reception time in each five-second bucket on later polls.
  final _received = <int, DateTime>{};
  List<DateTime> _recentTimes(DateTime now) {
    final end = now.difference(_start).inMicroseconds ~/ 5000000;
    _received.removeWhere((tick, _) => tick < end - 720);
    _received[end] = now;
    return [
      for (var tick = end - 720; tick <= end; tick++)
        _received[tick] ?? _start.add(Duration(seconds: tick * 5)),
    ];
  }

  Snapshot? _last;

  static const _seedRooms = [
    RoomInfo('Conference A', RoomKind.meeting, code: 'A-101'),
    RoomInfo('Open Office', RoomKind.office, code: 'A-102'),
    RoomInfo('Lab 204', RoomKind.lab, code: 'B-204'),
    RoomInfo('Studio', RoomKind.studio, code: 'B-205'),
    RoomInfo('Library', RoomKind.library, code: 'C-301'),
    RoomInfo('Lounge', RoomKind.lounge, code: 'C-302'),
  ];
  static String _deviceId(int index) =>
      'RS-${(index + 1).toString().padLeft(2, '0')}';
  static RoomDirectory _seed() => RoomDirectory(
    {for (final (i, room) in _seedRooms.indexed) 'room-${i + 1}': room},
    {
      for (var i = 0; i < _seedRooms.length * 2; i++)
        _deviceId(i): 'room-${i ~/ 2 + 1}',
    },
    classrooms: const {
      'room-1': Classroom(
        seats: 42,
        schedule: Schedule.middayClosure,
        facilities: {
          Facility.projector,
          Facility.board,
          Facility.video,
          Facility.power,
        },
        access: {Accessibility.stepFree, Accessibility.hearing},
      ),
      'room-2': Classroom(
        seats: 24,
        schedule: Schedule.unknown,
        facilities: {Facility.power, Facility.computers},
        access: {Accessibility.stepFree},
      ),
      'room-3': Classroom(
        seats: 32,
        schedule: Schedule.open,
        facilities: {
          Facility.projector,
          Facility.board,
          Facility.power,
          Facility.computers,
        },
        access: {Accessibility.desks, Accessibility.stepFree},
      ),
      'room-4': Classroom(
        seats: 26,
        schedule: Schedule.middayClosure,
        facilities: {Facility.board, Facility.tables, Facility.power},
        access: {Accessibility.stepFree},
      ),
      'room-5': Classroom(
        seats: 56,
        schedule: Schedule.open,
        facilities: {
          Facility.board,
          Facility.tables,
          Facility.power,
          Facility.projector,
        },
        access: {
          Accessibility.stepFree,
          Accessibility.desks,
          Accessibility.hearing,
        },
      ),
      'room-6': Classroom(seats: 12, schedule: Schedule.closed),
    },
  );
  static const _base = [
    [23.1, 47, 815, 49],
    [22.0, 42, 600, 46],
    [21.5, 50, 670, 40],
    [22.7, 46, 710, 45],
    [21.0, 41, 520, 32],
    [22.3, 43, 640, 52],
  ];

  @override
  Future<Snapshot> fetch() async {
    if (_unreachable(endpoint)) {
      throw StateError('Simulated address unavailable');
    }
    final mode = scenario;
    if (mode == Scenario.failure) throw StateError('Simulated request failure');
    if (mode == Scenario.slow) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    await management.restore();
    if (_start != management.log.origin) {
      _start = management.log.origin;
      _received.clear();
    }
    final lastChange = management.log.changes.lastOrNull?.at;
    final instant = _clock();
    final now = lastChange != null && instant.isBefore(lastChange)
        ? lastChange
        : instant;
    if (mode.interrupted) {
      final last =
          _last ??
          _build(now.subtract(const Duration(minutes: 8)), Scenario.live);
      return last.withInfrastructure(mode.faults, _restart);
    }
    final next = _build(now, mode).withInfrastructure(mode.faults, _restart);
    if (scenario == mode) _last = next;
    return next;
  }

  Snapshot _build(DateTime now, Scenario mode) {
    final elapsed = now.difference(_start).inMilliseconds / 60000;
    // Completed two-minute samples keep their timestamps across polls.
    // Append the same current observation shown by live monitoring.
    const interval = Duration(minutes: 2);
    const steps = 7 * 24 * 30;
    final step =
        (now.difference(_start).inMicroseconds / interval.inMicroseconds)
            .ceil();
    final times = [
      for (var i = step - steps; i < step; i++) _start.add(interval * i),
      now,
    ];
    // Retain the observation on each side of an edit between regular samples.
    void keepBoundaries(List<DateTime> ticks) {
      if (management.log.changes.isEmpty) return;
      final first = ticks.first;
      final distinct = ticks.toSet();
      for (final edit in management.log.changes) {
        for (final tick in [edit.observed, edit.at]) {
          if (tick.isAfter(first) && tick.isBefore(now) && distinct.add(tick)) {
            ticks.add(tick);
          }
        }
      }
      ticks.sort();
    }

    final recent = _recentTimes(now);
    keepBoundaries(times);
    keepBoundaries(recent);
    final samples = [...times, ...recent];
    // Leave genuine collection gaps in both resolutions on recovery. A tunnel
    // outage affects only remote reads, so its local samples are still present.
    _gaps.removeWhere((g) => g.end.isBefore(times.first));
    final gaps = {
      if (_gaps.isNotEmpty)
        for (final time in samples)
          if (_gaps.any((g) => !time.isBefore(g.start) && time.isBefore(g.end)))
            time,
    };
    final live =
        mode == Scenario.live ||
        mode == Scenario.slow ||
        mode.faults.isNotEmpty;
    final faults = mode == Scenario.sensors;
    final phase = elapsed % 12;
    final minutes = [
      for (final time in samples)
        time.difference(_start).inMicroseconds / 60000000,
    ];
    final daily = [
      for (final t in minutes)
        math.sin(t / 191 + .8) * .85 + math.sin(t / 48 + .45) * .48,
    ];
    final event = [
      for (final t in minutes) math.exp(-math.pow((t + 160) / 18, 2)),
    ];
    final inventory = <Device>[];
    final directory = management.directory;
    final additions = directory.registrations.entries.toList();
    final channels = <Metric, List<SensorSeries>>{};
    for (
      var index = 0;
      index < _seedRooms.length + additions.length &&
          mode != Scenario.empty &&
          mode != Scenario.noDevices;
      index++
    ) {
      final addition = index < _seedRooms.length
          ? null
          : additions[index - _seedRooms.length];
      final devices = List.generate(addition == null ? 2 : 1, (i) {
        final id = addition?.key ?? _deviceId(index * 2 + i);
        final stopped = directory.inactive[id];
        final offline =
            i == 1 &&
            ((index == 3 && live && (phase < 3 || phase >= 9)) ||
                (index == 1 && faults));
        final age = !offline
            ? 0
            : faults
            ? 3 + elapsed
            : phase < 3
            ? 3 + phase
            : phase - 9;
        return Device(
          id,
          active: stopped == null,
          name: addition != null
              ? addition.value.name
              : i == 0
              ? 'Climate monitor'
              : index == 5
              ? 'Room gateway'
              : 'Sound monitor',
          metrics: addition != null
              ? addition.value.metrics
              : i == 0
              ? const {Metric.temperature, Metric.humidity, Metric.co2}
              : index == 5
              ? const {}
              : const {Metric.noise},
          connected: !offline && stopped == null,
          lastSeen:
              stopped ??
              (mode == Scenario.communication && index == 0 && i == 0
                  ? _scenarioStart.subtract(const Duration(minutes: 8))
                  : now.subtract(Duration(seconds: (age * 60).round()))),
        );
      });
      final variation = List.generate(
        samples.length,
        (i) =>
            daily[i] +
            math.sin(minutes[i] / 18 + index * .35) * .22 +
            math.sin(minutes[i] / 8 + index) * .13,
      );
      inventory.addAll(devices);
      for (final metric in Metric.values) {
        final device = devices
            .where((d) => d.metrics.contains(metric))
            .firstOrNull;
        if (device == null) continue;
        // An unassigned new device has no room history yet.
        if (addition != null && !directory.moves.containsKey(device.id)) {
          continue;
        }
        final stale = faults && index == 2 && metric == Metric.humidity;
        final missing = faults && index == 0 && metric == Metric.co2;
        final failed = faults && index == 4 && metric == Metric.temperature;
        final last = stale
            ? _scenarioStart.subtract(const Duration(minutes: 18))
            : missing || failed
            ? _scenarioStart.subtract(const Duration(minutes: 2))
            : device.lastSeen;
        final values = List<double?>.generate(samples.length, (i) {
          if (samples[i].isAfter(last) || gaps.contains(samples[i])) {
            return null;
          }
          final t = minutes[i];
          // Keep the Studio gap in history after its device reconnects.
          if (live &&
              index == 3 &&
              metric == Metric.noise &&
              t > -3 &&
              (t % 12 < 3 || t % 12 > 9)) {
            return null;
          }
          final wave = variation[i];
          final base = _base[index % _base.length][metric.index];
          final drift =
              math.sin(1.7 * t + index) * .68 + math.sin(4.5 * t - index) * .32;
          final value = switch (metric) {
            Metric.temperature =>
              base + wave * 1.15 + event[i] * 1.85 + drift * .15,
            Metric.humidity =>
              base -
                  wave * 3.2 +
                  math.sin(t / 36) * 2 +
                  drift * .72 +
                  (live && index == 2 && t > -38 && t < 45 ? 20 : 0),
            Metric.co2 =>
              base +
                  wave * 82 +
                  math.sin(t / 27) * 44 +
                  drift * 16 +
                  (live && index == 0 && t > -6
                      ? 805 * (1 - ((t + 6) % 20 - 10).clamp(0, 5) / 6)
                      : 0),
            Metric.noise =>
              base +
                  3.8 * wave +
                  math.sin(t / 6 + index * .84) * 3 +
                  math.sin(t / 17 + index) * 2.4 +
                  event[i] * 4 +
                  drift * 2.8 +
                  math.sin(13 * t + index) * 1.3,
          };
          return metric.decimals == 0
              ? value.roundToDouble()
              : (value * 10).round() / 10;
        });
        channels
            .putIfAbsent(metric, () => [])
            .add(
              SensorSeries(
                device: device,
                sensorId:
                    '${const ['T', 'RH', 'CO2', 'MIC'][metric.index]}-${device.id.substring(3)}',
                failed: failed,
                values: values.sublist(0, times.length),
                liveValues: values.sublist(times.length),
                lastReading: last,
              ),
            );
      }
    }
    return projectRooms(
      directory: management.directory,
      revision: management.log.changes.length,
      times: times,
      recent: recent,
      inventory: inventory,
      channels: channels,
      empty: mode == Scenario.empty,
    );
  }
}
