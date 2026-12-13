import 'history_report.dart';

/// UTF-8 CSV with a stable numeric format and explicit UTC instants.
Iterable<String> historyCsv(HistoryReport report) sync* {
  yield 'timestamp_utc,room_id,room,device_id,sensor_id,metric,unit,value,condition,quality\r\n';
  final metric = report.metric;
  for (final reading in report.readings) {
    final trace = reading.trace;
    final row = [
      reading.time.toUtc().toIso8601String(),
      _cell(trace.room.id),
      _cell(trace.room.name),
      _cell(trace.sensor!.device.id),
      _cell(trace.sensor!.sensorId ?? ''),
      metric.name,
      metric.unit,
      reading.value?.toStringAsFixed(metric.decimals) ?? '',
      reading.condition.name,
      reading.quality.name,
    ].join(',');
    yield '$row\r\n';
  }
}

String _cell(String text) {
  // IDs and names may come from users. Keep spreadsheet formulas inert.
  if (RegExp(r'^\s*[=+@-]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}
