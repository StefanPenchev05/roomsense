import 'dart:io';
import 'dart:isolate';

import 'package:file_selector/file_selector.dart';

import '../application/history_csv.dart';
import '../application/history_report.dart';

Future<String?> saveHistoryCsv(HistoryReport report) async {
  final date = report.times.last.toIso8601String().split('T').first;
  final location = await getSaveLocation(
    suggestedName: 'roomsense-${report.metric.name}-$date.csv',
    acceptedTypeGroups: const [
      XTypeGroup(label: 'CSV', extensions: ['csv']),
    ],
  );
  if (location == null) return null;
  final path = location.path;
  await Isolate.run(() => writeHistoryCsv(report, File(path)));
  return path;
}

Future<void> writeHistoryCsv(HistoryReport report, File file) =>
    file.writeAsString(historyCsv(report).join(), flush: true);
