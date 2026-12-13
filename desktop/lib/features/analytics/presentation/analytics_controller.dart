import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';

import '../application/history_report.dart';
import '../domain/history_range.dart';

class AnalyticsScope extends InheritedNotifier<AnalyticsController> {
  const AnalyticsScope({
    super.key,
    required super.notifier,
    required super.child,
  });
  static AnalyticsController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AnalyticsScope>()!.notifier!;
}

/// Keep filters across navigation, but only derive history when it is visible.
class AnalyticsController extends ChangeNotifier {
  AnalyticsController(this.feed, {required this.refresh, required this.save}) {
    feed.addListener(_sync);
  }
  final TelemetryFeed feed;
  final VoidCallback refresh;
  final Future<String?> Function(HistoryReport) save;
  Metric _metric = Metric.temperature;
  Metric get metric => _metric;
  Set<String> _roomIds = const {};
  Set<String> get roomIds => _roomIds;
  HistoryRange _range = const HistoryRange.rolling(Period.day);
  HistoryRange get range => _range;
  Resolution _resolution = Resolution.halfHour;
  Resolution get resolution => _resolution;
  DisplayFormat _display = const DisplayFormat(Preferences());
  void useDisplay(DisplayFormat value) {
    if (_display.preferences.get(Pref.zone) !=
        value.preferences.get(Pref.zone)) {
      _report = null;
    }
    _display = value;
  }

  int get cachedPlots => _report?.cachedPlots ?? 0;
  void clearPlots() => _report?.clearPlots();
  HistoryReport? _report;
  HistoryReport? get report {
    final snapshot = feed.snapshot;
    if (snapshot == null) return null;
    return _report ??= HistoryReport(
      snapshot,
      metric: metric,
      display: _display,
      range: range,
      roomIds: roomIds,
    );
  }

  void _sync() {
    final snapshot = feed.snapshot;
    if (snapshot != null && snapshot.rooms.isNotEmpty && _roomIds.isNotEmpty) {
      _roomIds = Set.unmodifiable(
        _roomIds.intersection(snapshot.rooms.map((r) => r.id).toSet()),
      );
    }
    if (snapshot != _report?.snapshot) _report = null;
    notifyListeners();
  }

  void select({Metric? metric, Set<String>? rooms, HistoryRange? range}) {
    if (metric != null) _metric = metric;
    if (rooms != null) _roomIds = Set.unmodifiable(rooms);
    if (range != null) {
      _range = range;
      _resolution = switch (range.period) {
        Period.hour || Period.sixHours => Resolution.samples,
        Period.day => Resolution.halfHour,
        Period.week || null => Resolution.hour,
      };
    }
    _report = null;
    notifyListeners();
  }

  void setResolution(Resolution value) {
    _resolution = value;
    notifyListeners();
  }

  void reset() => select(
    metric: Metric.temperature,
    rooms: const {},
    range: const HistoryRange.rolling(Period.day),
  );

  @override
  void dispose() {
    feed.removeListener(_sync);
    super.dispose();
  }
}
