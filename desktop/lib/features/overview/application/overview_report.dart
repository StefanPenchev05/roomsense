import 'package:roomsense/features/telemetry/domain/environment.dart';

class Incident {
  const Incident(
    this.room,
    this.device,
    this.severity,
    this.description,
    this.since,
    this.acknowledged,
  );
  final Room room;
  final Device device;
  final Condition severity;
  final String description;
  final DateTime since;
  final bool acknowledged;
}

/// Derive the table, totals and alerts from exactly the same observations.
class OverviewReport {
  OverviewReport(this.snapshot, this.now) {
    for (final room in rooms) {
      if (snapshot.timestamps.isEmpty) {
        _conditions[room.id] = Condition.unknown;
      } else {
        _evaluate(room);
      }
    }
    alerts.sort((a, b) => b.since.compareTo(a.since));
  }

  final Snapshot snapshot;
  final DateTime now;
  final alerts = <Incident>[];
  final _conditions = <String, Condition>{};

  bool get outdated =>
      snapshot.timestamps.isNotEmpty &&
      now.difference(snapshot.syncedAt) >= staleAfter;
  List<Room> get rooms => snapshot.rooms;
  Iterable<Device> get devices => rooms.expand((room) => room.devices);
  int get connected => devices.where((device) => device.connected).length;
  Condition status(Room room) => _conditions[room.id]!;
  int count(Condition status) =>
      _conditions.values.where((c) => c == status).length;
  List<Incident> alertsFor(Room? room) =>
      room == null ? alerts : alerts.where((a) => a.room == room).toList();

  void _evaluate(Room room) {
    var status = Condition.unknown;
    void issue(
      Device device,
      Condition severity,
      String text,
      DateTime since,
      String type,
    ) {
      alerts.add(
        Incident(
          room,
          device,
          severity,
          text,
          since,
          snapshot.acknowledged.contains('${device.id}/$type'),
        ),
      );
      if (severity == Condition.critical || status != Condition.critical) {
        status = severity;
      }
    }

    for (final device in room.devices.where((d) => !d.connected)) {
      issue(
        device,
        Condition.warning,
        'Device offline',
        device.lastSeen,
        'offline',
      );
    }
    for (final metric in Metric.values) {
      for (final sensor in room.current(metric)) {
        if (!sensor.device.connected) continue;
        // An old snapshot must not turn a single outage into dozens of sensor
        // incidents or silently resolve existing threshold violations.
        final state = sensor.availability(outdated ? snapshot.syncedAt : now);
        if (state != Availability.current) {
          issue(
            sensor.device,
            Condition.warning,
            '${metric.label} ${state.name}',
            sensor.lastReading ?? snapshot.syncedAt,
            metric.name,
          );
          continue;
        }
        if (status == Condition.unknown) status = Condition.healthy;
        final value = sensor.values.last!;
        final severity = room.evaluate(metric, value);
        if (severity == Condition.healthy) continue;
        // Resolve recent crossings at the same precision as Live monitoring.
        DateTime? crossing(List<double?> values, List<DateTime> times) {
          for (var i = values.length - 2; i >= 0; i--) {
            final previous = values[i];
            if (previous == null ||
                room.evaluate(metric, previous, times[i]) != severity) {
              return times[i + 1];
            }
          }
          return null;
        }

        final since =
            crossing(sensor.liveValues, snapshot.liveTimestamps) ??
            crossing(sensor.values, snapshot.timestamps) ??
            snapshot.timestamps.first;
        final high = value >= room.bands(metric).$3;
        final label = metric == Metric.co2 ? 'CO₂' : metric.label.toLowerCase();
        issue(
          sensor.device,
          severity,
          '${high ? 'High' : 'Low'} $label',
          since,
          metric.name,
        );
      }
    }
    _conditions[room.id] = outdated ? Condition.unknown : status;
  }

  Trend trend(Metric metric, Period period, {Room? room}) {
    final times = snapshot.timestamps;
    if (times.isEmpty) {
      return Trend(metric, period, const [], Availability.unavailable, 0);
    }
    final start = times.last.subtract(period.duration);
    final selected = room == null ? rooms : [room];
    final active = [for (final item in selected) ...item.current(metric)];
    final current = [for (final item in selected) ?item.value(metric, now)];
    final history = [for (final item in selected) item.channels(metric)];
    final points = <Sample>[];
    for (var i = 0; i < times.length; i++) {
      if (times[i].isBefore(start)) continue;
      // Give each reporting room one vote, regardless of sensor count.
      final readings = i == times.length - 1 ? current : <double>[];
      if (i != times.length - 1) {
        for (final group in history) {
          var count = 0, total = 0.0;
          for (final sensor in group) {
            final value = sensor.values[i];
            if (value != null) {
              total += value;
              count++;
            }
          }
          if (count != 0) readings.add(total / count);
        }
      }
      points.add((
        time: times[i],
        value: readings.isEmpty ? null : _mean(readings),
      ));
    }
    final availability = current.isNotEmpty
        ? Availability.current
        : active.isEmpty
        ? Availability.unsupported
        : active.any((s) => s.failed)
        ? Availability.failed
        : active.any((s) => s.availability(now) == Availability.outdated)
        ? Availability.outdated
        : Availability.unavailable;
    return Trend(metric, period, points, availability, current.length);
  }
}

double _mean(List<double> values) =>
    values.reduce((a, b) => a + b) / values.length;
typedef Sample = ({DateTime time, double? value});

class Trend {
  Trend(
    this.metric,
    this.period,
    this.points,
    this.availability,
    this.contributors,
  );
  final Metric metric;
  final Period period;
  final List<Sample> points;
  final Availability availability;
  final int contributors;

  double? get current => points.lastOrNull?.value;
  double? get delta => current == null || points.first.value == null
      ? null
      : current! - points.first.value!;
  late final _values = points.map((p) => p.value).whereType<double>().toList();
  bool get hasData => _values.isNotEmpty;
  late final minimum = _values.reduce((a, b) => a < b ? a : b);
  late final maximum = _values.reduce((a, b) => a > b ? a : b);
  late final average = _mean(_values);

  /// Largest change within a continuous 30-minute window.
  late final change = _findChange();
  ({int index, double delta})? _findChange() {
    var start = 0;
    var largest = metric.changeLimit;
    ({int index, double delta})? found;
    for (var i = 0; i < points.length; i++) {
      final sample = points[i];
      if (sample.value == null) {
        start = i + 1;
        continue;
      }
      while (sample.time.difference(points[start].time) >
          const Duration(minutes: 30)) {
        start++;
      }
      if (sample.time.difference(points[start].time) !=
          const Duration(minutes: 30)) {
        continue;
      }
      final difference = sample.value! - points[start].value!;
      if (difference.abs() >= largest) {
        largest = difference.abs();
        found = (index: i, delta: difference);
      }
    }
    return found;
  }
}
