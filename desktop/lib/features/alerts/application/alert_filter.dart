import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/alerts.dart';

enum AlertOrder {
  newest('Newest first'),
  recent('Last occurrence'),
  oldest('Oldest first'),
  severity('Severity'),
  duration('Longest duration'),
  frequent('Most recurring');

  const AlertOrder(this.label);
  final String label;
}

class AlertFilter {
  AlertFilter({
    this.category,
    this.room,
    this.device,
    this.sensor,
    this.metric,
    this.from,
    this.until,
    this.active,
  });
  String search = '';
  String? room, device, sensor;
  Metric? metric;
  Severity? severity;
  AlertCategory? category;
  bool? active, acknowledged;
  DateTime? from, until;
  AlertOrder order = AlertOrder.newest;

  List<AlertRecord> apply(
    Iterable<AlertRecord> source,
    String user,
    DateTime now,
    String Function(String) tr,
  ) {
    if (from != null && until != null && from!.isAfter(until!)) return [];
    final query = search.trim().toLowerCase();
    final rows = source.where((r) {
      final f = r.origin;
      return (severity == null || r.severity == severity) &&
          (category == null || f.type.category == category) &&
          (active == null || r.active == active) &&
          (acknowledged == null ||
              r.acknowledgements.containsKey(user) == acknowledged) &&
          (room == null || f.roomId == room) &&
          (device == null || f.deviceId == device) &&
          (sensor == null || f.sensor == sensor) &&
          (metric == null || f.metric == metric) &&
          (from == null || !(r.resolved ?? now).isBefore(from!)) &&
          (until == null || !f.since.isAfter(until!)) &&
          (query.isEmpty ||
              [
                tr(f.title),
                tr(f.type.label),
                tr(f.type.category.label),
                tr(r.severity.label),
                f.roomName,
                f.deviceName,
                f.deviceId,
                f.sensor,
                if (f.metric != null) tr(f.metric!.label),
                r.acknowledgements[user]?.name,
                '#${r.id}',
              ].whereType<String>().join(' ').toLowerCase().contains(query));
    }).toList();
    rows.sort((a, b) {
      final diff = switch (order) {
        AlertOrder.newest => b.created.compareTo(a.created),
        AlertOrder.recent => b.last.compareTo(a.last),
        AlertOrder.oldest => a.created.compareTo(b.created),
        AlertOrder.duration => b.duration(now).compareTo(a.duration(now)),
        AlertOrder.severity => b.severity.index.compareTo(a.severity.index),
        AlertOrder.frequent => b.occurrence.compareTo(a.occurrence),
      };
      return diff == 0 ? b.id.compareTo(a.id) : diff;
    });
    return rows;
  }
}
