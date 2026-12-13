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
  bool _started = false;
  bool automatic = true;
  bool reconnect = true;
  Duration? timeout;
  DateTime? lastConnection;
  DateTime? lastSync;
  bool timedOut = false;

  void configure({
    required bool auto,
    required bool retry,
    required Duration limit,
  }) {
    reconnect = retry;
    timeout = limit;
    if (automatic == auto) return;
    automatic = auto;
    _timer?.cancel();
    _timer = automatic && _started ? _poll() : null;
  }

  int _generation = 0;
  bool loading = false;
  bool failed = false;
  Snapshot? snapshot;
  late DateTime observedAt = _clock();
  Duration get timeSinceUpdate => _clock().difference(observedAt);

  void start() {
    _started = true;
    if (automatic) _timer ??= _poll();
    refresh();
  }

  Timer _poll() => Timer.periodic(_interval, (_) {
    if (!loading && (reconnect || !failed && snapshot?.online == true)) {
      refresh();
    }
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
    timedOut = false;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final limit = timeout;
      final requestData = _repository.fetch();
      final result = await (limit == null
          ? requestData
          : requestData.timeout(limit));
      if (request == _generation) {
        snapshot = result;
        if (result.online) {
          lastConnection = _clock();
          if (result.timestamps.isNotEmpty) lastSync = result.syncedAt;
        }
      }
    } on TimeoutException {
      if (request == _generation) {
        failed = true;
        timedOut = true;
      }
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
    _started = false;
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
