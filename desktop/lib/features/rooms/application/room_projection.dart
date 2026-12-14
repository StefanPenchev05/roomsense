import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/room_directory.dart';

/// Project physical channels through their assignment intervals. A moved
/// device contributes readings only where it was installed at sample time.
Snapshot projectRooms({
  required RoomDirectory directory,
  required int revision,
  required List<DateTime> times,
  required List<DateTime> recent,
  required List<Device> inventory,
  required Map<Metric, List<SensorSeries>> channels,
  required bool empty,
}) {
  final active = <Room>[], archived = <Room>[];
  if (!empty) {
    for (final entry in directory.entries.entries) {
      final id = entry.key;
      final devices = inventory
          .where((d) => directory.assignments[d.id] == id)
          .toList();
      final history = <Metric, List<SensorSeries>>{};
      final sensors = <Metric, SensorSeries>{};
      for (final entry in channels.entries) {
        final metric = entry.key;
        for (final source in entry.value) {
          final device = source.device.id;
          final current = directory.assignments[device] == id;
          final spans = directory.intervals(device, id);
          if (!current && spans.isEmpty) continue;
          final masked = spans.isEmpty
              ? source
              : _mask(source, spans, times, recent);
          if (current) sensors.putIfAbsent(metric, () => masked);
          history.putIfAbsent(metric, () => []).add(masked);
        }
      }
      final retired = directory.archived.contains(id);
      (retired ? archived : active).add(
        Room(
          id: id,
          name: entry.value.name,
          devices: devices,
          sensors: sensors,
          history: history,
          archived: retired,
          limits: directory.limits[id] ?? const [],
        ),
      );
    }
  }
  return Snapshot(
    rooms: active,
    archivedRooms: archived,
    revision: revision,
    inactive: inventory.where((d) => !d.active).toList(),
    unassigned: [
      for (final d in inventory)
        if (d.active && directory.assignments[d.id] == null) d,
    ],
    timestamps: times,
    liveTimestamps: recent,
    piOnline: true,
    backendOnline: true,
    acknowledged: const {'RS-05/humidity'},
  );
}

SensorSeries _mask(
  SensorSeries channel,
  List<Occupancy> spans,
  List<DateTime> times,
  List<DateTime> live,
) {
  DateTime? last;
  bool includes(DateTime t) => spans.any(
    (s) =>
        (s.start == null || !t.isBefore(s.start!)) &&
        (s.end == null || t.isBefore(s.end!)),
  );
  if (channel.lastReading != null && includes(channel.lastReading!)) {
    last = channel.lastReading;
  }
  List<double?> filter(List<DateTime> ticks, List<double?> values) =>
      List.generate(ticks.length, (i) {
        final t = ticks[i];
        if (!includes(t)) return null;
        if (values[i] != null && (last == null || t.isAfter(last!))) last = t;
        return values[i];
      });
  return SensorSeries(
    device: channel.device,
    sensorId: channel.sensorId,
    intervals: spans,
    failed: channel.failed,
    values: filter(times, channel.values),
    liveValues: filter(live, channel.liveValues),
    lastReading: last,
  );
}
