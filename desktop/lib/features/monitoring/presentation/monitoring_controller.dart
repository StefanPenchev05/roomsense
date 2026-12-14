import 'package:flutter/foundation.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';

import '../application/monitoring_report.dart';

class MonitoringController extends ChangeNotifier {
  MonitoringController(this.feed, {required this.requestRefresh}) {
    feed.addListener(_received);
    _received();
  }
  final TelemetryFeed feed;
  final VoidCallback requestRefresh;
  Duration backgroundInterval = TelemetryFeed.defaultInterval;
  void setBackgroundInterval(Duration value) {
    backgroundInterval = value;
    if (!_active) feed.setInterval(value);
  }

  bool _active = false;
  bool paused = false;
  bool _step = false;
  Duration interval = const Duration(seconds: 5);
  Window window = Window.fifteen;
  Set<String> roomIds = {};
  Set<Metric> metrics = {};
  String? deviceId;
  String? sensorId;
  Snapshot? _frame;
  late DateTime _frameTime;
  bool _failed = false;
  MonitoringReport? report;

  bool get filtered =>
      roomIds.isNotEmpty ||
      deviceId != null ||
      sensorId != null ||
      metrics.isNotEmpty;

  void setActive(bool value) {
    if (_active == value) return;
    _active = value;
    feed.setInterval(value ? interval : backgroundInterval);
    if (value &&
        feed.automatic &&
        (feed.reconnect || feed.snapshot?.online == true) &&
        !paused &&
        !feed.loading &&
        !feed.failed &&
        feed.snapshot != null &&
        feed.timeSinceUpdate >= interval) {
      feed.refresh();
    }
  }

  void _received() {
    if (feed.snapshot == null) {
      // A replacement simulation invalidates even a paused frame.
      paused = false;
      _step = false;
      _frame = null;
      report = null;
    } else if (!feed.loading &&
        (!paused || _step || _frame?.revision != feed.snapshot!.revision)) {
      _step = false;
      _frame = feed.snapshot;
      _frameTime = feed.observedAt;
      _failed = feed.failed;
      final rooms = _frame!.rooms;
      roomIds = roomIds.where((id) => rooms.any((r) => r.id == id)).toSet();
      final selected = rooms.where(
        (r) => roomIds.isEmpty || roomIds.contains(r.id),
      );
      if (!selected.expand((r) => r.devices).any((d) => d.id == deviceId)) {
        deviceId = null;
      }
      if (!selected
          .expand((r) => Metric.values.expand(r.current))
          .any((s) => s.sensorId == sensorId)) {
        sensorId = null;
      }
      _project();
      return;
    }
    notifyListeners();
  }

  void _project() {
    final frame = _frame;
    if (frame == null) return;
    report = MonitoringReport(
      snapshot: frame,
      now: _frameTime,
      window: window,
      roomIds: roomIds,
      deviceId: deviceId,
      sensorId: sensorId,
      metrics: metrics,
      failed: _failed,
    );
    notifyListeners();
  }

  /// Apply a deep link in one projection, always against the latest frame.
  void inspect(
    Set<String> rooms, {
    Metric? metric,
    String? device,
    String? sensor,
  }) {
    paused = false;
    roomIds = rooms;
    metrics = {?metric};
    deviceId = device;
    sensorId = sensor;
    _received();
  }

  void selectRooms(Set<String> ids) {
    roomIds = ids;
    deviceId = null;
    sensorId = null;
    _project();
  }

  void resetFilters() {
    metrics = {};
    selectRooms({});
  }

  void selectDevice(String? id) {
    deviceId = id;
    selectSensor(null);
  }

  void selectSensor(String? id) {
    sensorId = id;
    // Keep an existing measurement comparison when the chosen hardware supports it.
    if (metrics.isNotEmpty) {
      final compatible = <Metric>{
        for (final room in _frame!.rooms)
          if (roomIds.isEmpty || roomIds.contains(room.id))
            for (final metric in Metric.values)
              for (final sensor in room.current(metric))
                if ((deviceId == null || sensor.device.id == deviceId) &&
                    (sensorId == null || sensor.sensorId == sensorId))
                  metric,
      };
      metrics = metrics.intersection(compatible);
    }
    _project();
  }

  void selectMetrics(Set<Metric> value) {
    metrics = value;
    _project();
  }

  void selectWindow(Window value) {
    window = value;
    _project();
  }

  void setInterval(Duration value) {
    interval = value;
    if (_active) feed.setInterval(value);
    notifyListeners();
  }

  void togglePause() {
    paused = !paused;
    if (!paused) {
      _received();
    } else {
      notifyListeners();
    }
  }

  void refresh() {
    _step = paused;
    requestRefresh();
  }

  @override
  void dispose() {
    feed.removeListener(_received);
    super.dispose();
  }
}
