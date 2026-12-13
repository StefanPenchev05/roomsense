import 'package:roomsense/features/telemetry/domain/environment.dart';

typedef PastAlert = ({
  Metric metric,
  String device,
  Condition severity,
  DateTime from,
  DateTime until,
});

/// Group consecutive violations using the limits in force at each sample.
/// Gaps end a run. Open incidents are shown by the shared overview report.
List<PastAlert> pastAlerts(Snapshot snapshot, Room room) {
  final items = <PastAlert>[];
  for (final metric in Metric.values) {
    for (final sensor in room.channels(metric)) {
      var last = Condition.unknown;
      DateTime? start, previous;
      for (final (index, value) in sensor.values.indexed) {
        final time = snapshot.timestamps[index];
        final state = value == null
            ? Condition.unknown
            : room.evaluate(metric, value, time);
        if (state != last) {
          if (start != null) {
            items.add((
              metric: metric,
              device: sensor.device.id,
              severity: last,
              from: start,
              until: previous!,
            ));
          }
          start = state == Condition.critical || state == Condition.warning
              ? time
              : null;
          last = state;
        }
        previous = time;
      }
    }
  }
  return items..sort((a, b) => b.until.compareTo(a.until));
}
