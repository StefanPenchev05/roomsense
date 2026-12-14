import 'package:roomsense/features/users/domain/access.dart';

import 'dart:io';
import 'dart:isolate';

import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:file_selector/file_selector.dart';

import '../application/history_csv.dart';
import '../application/history_report.dart';

Future<String?> saveHistoryCsv(
  HistoryReport report,
  DisplayFormat display, {
  required PermissionCheck authorize,
}) async {
  if (!authorize(Permission.export)) throw AccessFailure.denied;
  final date = display
      .local(report.times.last)
      .toIso8601String()
      .split('T')
      .first;
  final suffix = display.preferences.get(Pref.exportName) == 'dated'
      ? '-$date'
      : '';
  final location = await getSaveLocation(
    suggestedName: 'roomsense-${report.metric.name}$suffix.csv',
    acceptedTypeGroups: const [
      XTypeGroup(label: 'CSV', extensions: ['csv']),
    ],
  );
  if (location == null) return null;
  if (!authorize(Permission.export)) throw AccessFailure.denied;
  final path = location.path;
  await Isolate.run(() => writeHistoryCsv(report, File(path), display));
  return path;
}

Future<void> writeHistoryCsv(
  HistoryReport report,
  File file, [
  DisplayFormat display = const DisplayFormat(Preferences()),
]) async {
  // Flutter initializes locale data on the UI isolate only.
  if (display.preferences.get(Pref.csvRegional)) {
    await initializeDateFormatting();
  }
  await file.writeAsString(historyCsv(report, display).join(), flush: true);
}
