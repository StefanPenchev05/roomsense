import 'dart:async';

import 'package:flutter/foundation.dart';

import '../application/overview_report.dart';
import '../domain/environment.dart';

/// The shell owns one controller so that navigation retains filters and sync state.
class OverviewController extends ChangeNotifier {
  OverviewController(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final OverviewRepository _repository;
  final DateTime Function() _clock;
  OverviewReport? report;
  Metric metric = Metric.temperature;
  Period period = Period.sixHours;
  String? _roomId;
  Room? get room => report?.rooms.where((r) => r.id == _roomId).firstOrNull;
  bool loading = false;
  bool failed = false;
  Timer? _timer;
  int _generation = 0;

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (!loading) refresh();
    });
    refresh();
  }

  Future<void> refresh({bool reset = false}) async {
    final request = ++_generation;
    if (reset) report = null;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final data = await _repository.fetch();
      if (request != _generation) return;
      report = OverviewReport(data, _clock());
      if (room == null || data.rooms.every((r) => r.devices.isEmpty)) {
        _roomId = null;
      }
    } catch (_) {
      if (request != _generation) return;
      failed = true;
      final cached = report?.snapshot;
      if (cached != null) report = OverviewReport(cached, _clock());
    } finally {
      if (request == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void selectRoom(Room? value) {
    _roomId = value?.id;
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
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
