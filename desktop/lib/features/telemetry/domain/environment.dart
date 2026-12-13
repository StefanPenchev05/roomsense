enum Condition { healthy, warning, critical, unknown }

const staleAfter = Duration(minutes: 5);

enum Availability { current, unavailable, outdated, failed, unsupported }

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
  final (double, double, double, double) bands;
  final double changeLimit;

  Condition evaluate(double value) {
    final (lowCritical, lowWarning, highWarning, highCritical) = bands;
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

class Device {
  const Device(this.id, {required this.connected, required this.lastSeen});
  final String id;
  final bool connected;
  final DateTime lastSeen;
}

/// Values are aligned with the snapshot's timestamps. Gaps remain null.
class SensorSeries {
  const SensorSeries({
    required this.device,
    this.sensorId,
    this.failed = false,
    this.liveValues = const [],
    required this.values,
    required this.lastReading,
  });
  final Device device;
  final String? sensorId;
  final bool failed;

  /// Fine-grained samples aligned with Snapshot.liveTimestamps, when supplied.
  final List<double?> liveValues;
  final List<double?> values;
  final DateTime? lastReading;

  Availability availability(DateTime now) {
    if (failed) return Availability.failed;
    if (lastReading != null && now.difference(lastReading!) >= staleAfter) {
      return Availability.outdated;
    }
    return lastReading == null || values.last == null || !device.connected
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
  });
  final String id;
  final String name;
  final List<Device> devices;
  final Map<Metric, SensorSeries> sensors;

  Availability availability(Metric metric, DateTime now) =>
      sensors[metric]?.availability(now) ?? Availability.unsupported;

  int get connected => devices.where((d) => d.connected).length;
}

class Snapshot {
  const Snapshot({
    required this.rooms,
    required this.timestamps,
    this.liveTimestamps = const [],
    required this.piOnline,
    required this.backendOnline,
    this.acknowledged = const {},
  });

  final List<Room> rooms;
  final List<DateTime> timestamps;
  final List<DateTime> liveTimestamps;
  final bool piOnline;
  final bool backendOnline;
  final Set<String> acknowledged;

  bool get online => piOnline && backendOnline;
  DateTime get syncedAt => timestamps.last;
}

abstract interface class TelemetryRepository {
  Future<Snapshot> fetch();
}
