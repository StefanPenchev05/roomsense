import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';

import 'history_report.dart';

/// Snapshot the export configuration together with the report.
Iterable<String> historyCsv(
  HistoryReport report, [
  DisplayFormat display = const DisplayFormat(Preferences()),
]) sync* {
  final prefs = display.preferences;
  final delimiter = prefs.get(Pref.delimiter);
  final regional = prefs.get(Pref.csvRegional);
  final formatted = prefs.get(Pref.csvDisplay);
  if (prefs.get(Pref.csvHeader)) {
    final header = [
      regional ? 'timestamp_local' : 'timestamp_utc',
      'room_id',
      'room',
      'device_id',
      'sensor_id',
      'metric',
      'unit',
      'value',
      'condition',
      'quality',
    ].join(delimiter);
    yield '$header\r\n';
  }
  final metric = report.metric;
  for (final reading in report.readings) {
    if (!prefs.get(Pref.csvGaps) && reading.value == null) continue;
    final trace = reading.trace;
    final row = [
      regional
          ? _cell(
              '${display.timestamp(reading.time)} ${display.local(reading.time).timeZoneName}',
            )
          : reading.time.toUtc().toIso8601String(),
      _cell(trace.room.id),
      _cell(trace.room.name),
      _cell(trace.sensor!.device.id),
      _cell(trace.sensor!.sensorId ?? ''),
      metric.name,
      formatted ? display.unit(metric) : metric.unit,
      reading.value == null
          ? ''
          : formatted
          ? display.format(metric, reading.value!, units: false, numeric: true)
          : reading.value!.toStringAsFixed(metric.decimals),
      reading.condition.name,
      reading.quality.name,
    ].join(delimiter);
    yield '$row\r\n';
  }
}

String _cell(String text) {
  // IDs and names may come from users. Keep spreadsheet formulas inert.
  if (RegExp(r'^\s*[=+@-]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}
