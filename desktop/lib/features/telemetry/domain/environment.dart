import 'infrastructure.dart';
export 'infrastructure.dart';

enum Condition { healthy, warning, critical, unknown }

const staleAfter = Duration(minutes: 5);

enum Availability { current, unavailable, outdated, failed, unsupported }

typedef Bands = (double, double, double, double);
typedef LimitRevision = ({DateTime since, Map<Metric, Bands> overrides});
typedef Occupancy = ({DateTime? start, DateTime? end});

/// Illustrative demo bands, configurable independently of the widgets.
enum Metric {
  temperature('Temperature', '°C', 1, (15, 18, 26, 30), 1.5),
  humidity('Humidity', '%', 0, (20, 30, 60, 75), 6),
  co2('CO₂', 'ppm', 0, (0, 0, 1000, 1500), 200),
  noise('Noise', 'dBA', 0, (0, 0, 65, 80), 12);

  const Metric(
    this.label,
    this.unit,
    this.decimals,
    this.bands,
    this.changeLimit,
  );
  final String label;
  final String unit;
  final int decimals;
  final Bands bands;
  final double changeLimit;

  bool get twoSided => this == temperature || this == humidity;

  bool validBands(Bands limits) {
    final (lc, lw, hw, hc) = limits;
    final max = switch (this) {
      Metric.temperature => 150,
      Metric.humidity => 100,
      Metric.noise => 200,
      Metric.co2 => 1000000,
    };
    return (twoSided
            ? lc >= (this == temperature ? -100 : 0) && lc < lw
            : lc == 0 && lw == 0) &&
        lw < hw &&
        hw < hc &&
        hc <= max;
  }

  Condition evaluate(double value, [Bands? limits]) {
    final (lowCritical, lowWarning, highWarning, highCritical) =
        limits ?? bands;
    if (value < lowCritical || value >= highCritical) return Condition.critical;
    if (value < lowWarning || value >= highWarning) return Condition.warning;
    return Condition.healthy;
  }
}

enum Period {
  hour('1h', Duration(hours: 1)),
  sixHours('6h', Duration(hours: 6)),
  day('24h', Duration(days: 1)),
  week('7d', Duration(days: 7));

  const Period(this.label, this.duration);
  final String label;
  final Duration duration;
}

enum LinkState {
  online('Online'),
  offline('Offline'),
  unknown('Unknown'),
  inactive('Inactive'),
  silent('No response');

  const LinkState(this.label);
  final String label;
}

class Device {
  const Device(
    this.id, {
    required this.connected,
    this.active = true,
    required this.lastSeen,
    this.metrics = const {},
    this.name = '',
  });
  final Set<Metric> metrics;
  final String name;
  final String id;
  final bool connected, active;
  final DateTime lastSeen;

  /// A connected transport with no recent contact is a silent device.
  LinkState linkAt(DateTime now, {bool unknown = false}) {
    if (!active) return LinkState.inactive;
    if (unknown) return LinkState.unknown;
    if (!connected) return LinkState.offline;
    return now.difference(lastSeen) >= staleAfter
        ? LinkState.silent
        : LinkState.online;
  }
}

/// Values are aligned with the snapshot's timestamps. Gaps remain null.
class SensorSeries {
  const SensorSeries({
    required this.device,
    this.sensorId,
    this.failed = false,
    this.intervals = const [],
    this.liveValues = const [],
    required this.values,
    required this.lastReading,
  });
  final Device device;
  final String? sensorId;
  final bool failed;
  // Empty for sources without assignment history.
  final List<Occupancy> intervals;
  bool assignedAt(DateTime time) =>
      intervals.isEmpty ||
      intervals.any(
        (span) =>
            (span.start == null || !time.isBefore(span.start!)) &&
            (span.end == null || time.isBefore(span.end!)),
      );

  /// Fine-grained samples aligned with Snapshot.liveTimestamps, when supplied.
  final List<double?> liveValues;
  final List<double?> values;
  final DateTime? lastReading;

  Availability availability(DateTime now) {
    if (failed) return Availability.failed;
    if (lastReading != null && now.difference(lastReading!) >= staleAfter) {
      return Availability.outdated;
    }
    return lastReading == null || values.lastOrNull == null || !device.connected
        ? Availability.unavailable
        : Availability.current;
  }
}

class Room {
  const Room({
    required this.id,
    required this.name,
    required this.devices,
    required this.sensors,
    this.history = const {},
    this.limits = const [],
    this.archived = false,
  });
  final String id;
  final String name;
  final List<Device> devices;
  final Map<Metric, SensorSeries> sensors;

  final bool archived;
  final List<LimitRevision> limits;

  Bands bands(Metric metric, [DateTime? time]) {
    for (final change in limits.reversed) {
      if (time == null || !time.isBefore(change.since)) {
        return change.overrides[metric] ?? metric.bands;
      }
    }
    return metric.bands;
  }

  Condition evaluate(Metric metric, double value, [DateTime? time]) =>
      metric.evaluate(value, bands(metric, time));

  // Channels stay addressable for historical queries after a device moves.
  final Map<Metric, List<SensorSeries>> history;
  List<SensorSeries> channels(Metric metric) =>
      history[metric] ?? [?sensors[metric]];

  Iterable<SensorSeries> current(Metric metric) =>
      channels(metric).where((s) => devices.any((d) => d.id == s.device.id));

  Availability availability(Metric metric, DateTime now) {
    final states = current(metric).map((s) => s.availability(now)).toSet();
    for (final state in [
      Availability.current,
      Availability.failed,
      Availability.outdated,
      Availability.unavailable,
    ]) {
      if (states.contains(state)) return state;
    }
    return Availability.unsupported;
  }

  double? value(Metric metric, DateTime now) {
    final values = current(metric)
        .where((s) => s.availability(now) == Availability.current)
        .map((s) => s.values.last!)
        .toList();
    return values.isEmpty
        ? null
        : values.reduce((a, b) => a + b) / values.length;
  }

  DateTime? get lastMeasurement {
    DateTime? last;
    for (final m in Metric.values) {
      for (final channel in channels(m)) {
        final time = channel.lastReading;
        if (time != null && (last == null || time.isAfter(last))) last = time;
      }
    }
    return last;
  }

  int get connected => devices.where((d) => d.connected).length;
  int onlineAt(DateTime now) =>
      devices.where((d) => d.linkAt(now) == LinkState.online).length;
}

class Snapshot {
  const Snapshot({
    required this.rooms,
    this.archivedRooms = const [],
    this.unassigned = const [],
    this.inactive = const [],
    this.revision = 0,
    required this.timestamps,
    this.liveTimestamps = const [],
    required this.piOnline,
    required this.backendOnline,
    this.acknowledged = const {},
    this.faults = const {},
    this.restartedAt,
  });

  final List<Room> rooms;
  final List<Room> archivedRooms;
  final List<Device> unassigned, inactive;
  final int revision;
  List<Room> get historyRooms => [...rooms, ...archivedRooms];
  Iterable<Device> get inventory => activeInventory.followedBy(inactive);
  Iterable<Device> get activeInventory =>
      rooms.expand((r) => r.devices).followedBy(unassigned);
  final List<DateTime> timestamps;
  final List<DateTime> liveTimestamps;
  final bool piOnline;
  final bool backendOnline;
  final Set<String> acknowledged;

  final Set<SystemFault> faults;
  final DateTime? restartedAt;
  Set<SystemFault> get issues => {
    if (!piOnline)
      SystemFault.server
    else if (!backendOnline)
      SystemFault.backend,
    ...faults,
  };
  String? get interruption =>
      issues.where((f) => f.interruptsSync).firstOrNull?.label;
  bool get online => interruption == null;
  bool get apiReady => issues.readyForRequests;
  String get backendStatus => !piOnline
      ? 'Unknown'
      : !backendOnline
      ? 'Disconnected'
      : apiReady
      ? 'Connected'
      : 'Not ready';
  bool get remoteAvailable => issues.remoteReachable;
  Snapshot withInfrastructure(Set<SystemFault> faults, DateTime? restartedAt) =>
      Snapshot(
        rooms: rooms,
        archivedRooms: archivedRooms,
        unassigned: unassigned,
        inactive: inactive,
        revision: revision,
        timestamps: timestamps,
        liveTimestamps: liveTimestamps,
        acknowledged: acknowledged,
        piOnline: !faults.contains(SystemFault.server),
        backendOnline:
            !faults.contains(SystemFault.server) &&
            !faults.contains(SystemFault.backend),
        faults: faults,
        restartedAt: restartedAt,
      );
  DateTime get syncedAt => timestamps.last;
}

abstract interface class TelemetryRepository {
  Future<Snapshot> fetch();
}
