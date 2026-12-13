import 'dart:math' as math;

import '../domain/environment.dart';

enum Scenario {
  live('Live simulation'),
  normal('Healthy building'),
  sensors('Sensor issues'),
  offline('Server offline'),
  backend('Backend disconnected'),
  empty('No rooms'),
  noDevices('No devices'),
  slow('Slow connection'),
  failure('Request error');

  const Scenario(this.label);
  final String label;
}

class SimulatedTelemetryRepository implements TelemetryRepository {
  SimulatedTelemetryRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _start = (clock ?? DateTime.now)();
  final DateTime Function() _clock;
  DateTime _start;
  void reset() {
    _start = _clock();
    _scenarioStart = _start;
    _scenario = Scenario.live;
    _last = null;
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
    return switch (scenario) {
      Scenario.offline => 'Raspberry Pi offline',
      Scenario.backend => 'Backend disconnected',
      Scenario.failure => 'Request failed',
      _ => null,
    };
  }

  Scenario _scenario = Scenario.live;
  Scenario get scenario => _scenario;
  late DateTime _scenarioStart = _start;
  set scenario(Scenario value) {
    if (value == _scenario) return;
    _scenario = value;
    _scenarioStart = _clock();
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

  static const _names = [
    'Conference A',
    'Open Office',
    'Lab 204',
    'Studio',
    'Library',
    'Lounge',
  ];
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
    final now = _clock();
    if (mode == Scenario.offline || mode == Scenario.backend) {
      final last =
          _last ??
          _build(now.subtract(const Duration(minutes: 8)), Scenario.live);
      return Snapshot(
        rooms: last.rooms,
        timestamps: last.timestamps,
        liveTimestamps: last.liveTimestamps,
        acknowledged: last.acknowledged,
        piOnline: mode != Scenario.offline,
        backendOnline: false,
      );
    }
    final next = _build(now, mode);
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
    final recent = _recentTimes(now);
    final samples = [...times, ...recent];
    final live = mode == Scenario.live || mode == Scenario.slow;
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
    final rooms = <Room>[];
    for (
      var index = 0;
      index < _names.length && mode != Scenario.empty;
      index++
    ) {
      final id = 'room-${index + 1}';
      if (mode == Scenario.noDevices) {
        rooms.add(
          Room(
            id: id,
            name: _names[index],
            devices: const [],
            sensors: const {},
          ),
        );
        continue;
      }
      final devices = List.generate(2, (i) {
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
          'RS-${(index * 2 + i + 1).toString().padLeft(2, '0')}',
          connected: !offline,
          lastSeen: now.subtract(Duration(seconds: (age * 60).round())),
        );
      });
      final variation = List.generate(
        samples.length,
        (i) =>
            daily[i] +
            math.sin(minutes[i] / 18 + index * .35) * .22 +
            math.sin(minutes[i] / 8 + index) * .13,
      );
      final sensors = <Metric, SensorSeries>{};
      for (final metric in Metric.values) {
        if (metric == Metric.noise && index == 5) continue;
        final device = devices[metric == Metric.noise ? 1 : 0];
        final stale = faults && index == 2 && metric == Metric.humidity;
        final missing = faults && index == 0 && metric == Metric.co2;
        final failed = faults && index == 4 && metric == Metric.temperature;
        final last = stale
            ? _scenarioStart.subtract(const Duration(minutes: 18))
            : missing || failed
            ? _scenarioStart.subtract(const Duration(minutes: 2))
            : device.lastSeen;
        final values = List<double?>.generate(samples.length, (i) {
          if (samples[i].isAfter(last)) return null;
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
          final base = _base[index][metric.index];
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
        sensors[metric] = SensorSeries(
          device: device,
          sensorId:
              '${const ['T', 'RH', 'CO2', 'MIC'][metric.index]}-${device.id.substring(3)}',
          failed: failed,
          values: values.sublist(0, times.length),
          liveValues: values.sublist(times.length),
          lastReading: last,
        );
      }
      rooms.add(
        Room(id: id, name: _names[index], devices: devices, sensors: sensors),
      );
    }
    return Snapshot(
      rooms: rooms,
      timestamps: times,
      liveTimestamps: recent,
      piOnline: true,
      backendOnline: true,
      acknowledged: const {'RS-05/humidity'},
    );
  }
}
