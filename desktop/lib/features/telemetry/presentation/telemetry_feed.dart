import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/environment.dart';

/// One polling lifecycle for the desktop session, including simulated outages.
class TelemetryFeed extends ChangeNotifier {
  TelemetryFeed(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final TelemetryRepository _repository;
  final DateTime Function() _clock;
  static const defaultInterval = Duration(seconds: 30);
  Duration _interval = defaultInterval;
  Duration get interval => _interval;
  Timer? _timer;
  int _generation = 0;
  bool loading = false;
  bool failed = false;
  Snapshot? snapshot;
  late DateTime observedAt = _clock();
  Duration get timeSinceUpdate => _clock().difference(observedAt);

  void start() {
    _timer ??= _poll();
    refresh();
  }

  Timer _poll() => Timer.periodic(_interval, (_) {
    if (!loading) refresh();
  });

  void setInterval(Duration value) {
    if (_interval == value) return;
    _interval = value;
    if (_timer != null) {
      _timer!.cancel();
      _timer = _poll();
    }
  }

  Future<void> refresh({bool reset = false}) async {
    final request = ++_generation;
    if (reset) {
      snapshot = null;
      // A new simulation starts a fresh interval. A pending periodic tick
      // must not immediately replace the scenario's loading or error state.
      if (_timer != null) {
        _timer!.cancel();
        _timer = _poll();
      }
    }
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final result = await _repository.fetch();
      if (request == _generation) snapshot = result;
    } catch (_) {
      if (request == _generation) failed = true;
    } finally {
      if (request == _generation) {
        observedAt = _clock();
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
