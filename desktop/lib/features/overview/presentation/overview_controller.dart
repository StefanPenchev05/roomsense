import 'package:flutter/foundation.dart';
import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';

import '../application/overview_report.dart';

/// The shell owns one controller so that navigation retains filters and sync state.
class OverviewController extends ChangeNotifier {
  OverviewController(
    TelemetryRepository repository, {
    DateTime Function()? clock,
  }) : feed = TelemetryFeed(repository, clock: clock) {
    feed.addListener(_onUpdate);
  }
  final TelemetryFeed feed;
  OverviewReport? report;
  AlertBook? _book;
  String? _user;
  Metric metric = Metric.temperature;
  Period period = Period.sixHours;
  String? _roomId;
  Room? get room => report?.rooms.where((r) => r.id == _roomId).firstOrNull;
  bool get loading => feed.loading;
  bool get failed => feed.failed;

  void start() => feed.start();
  Future<void> refresh({bool reset = false}) => feed.refresh(reset: reset);

  void _onUpdate() {
    final data = feed.snapshot;
    if (data == null) {
      report = null;
    } else if (!loading) {
      report = OverviewReport(
        data,
        feed.observedAt,
        active: _book?.active,
        user: _user,
      );
      if (room == null || data.rooms.every((r) => r.devices.isEmpty)) {
        _roomId = null;
      }
    }
    notifyListeners();
  }

  void applyAlerts(AlertBook book, String user) {
    _book = book;
    _user = user;
    final snapshot = feed.snapshot;
    if (snapshot == null) return;
    report = OverviewReport(
      snapshot,
      feed.observedAt,
      active: book.active,
      user: user,
    );
    notifyListeners();
  }

  void selectRoom(Room? value) {
    selectRoomId(value?.id);
  }

  void selectRoomId(String? id) {
    _roomId = id;
    notifyListeners();
  }

  void selectMetric(Metric value) {
    metric = value;
    notifyListeners();
  }

  void selectPeriod(Period value) {
    period = value;
    notifyListeners();
  }

  @override
  void dispose() {
    feed.dispose();
    super.dispose();
  }
}
