import 'package:flutter/widgets.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'alert_controller.dart';

enum AlertTab {
  active('Active'),
  history('History'),
  rules('Rules'),
  inbox('Notifications');

  const AlertTab(this.label);
  final String label;
}

class AlertRequest {
  const AlertRequest({
    this.tab = AlertTab.active,
    this.category,
    this.room,
    this.device,
    this.sensor,
    this.metric,
    this.from,
    this.until,
  });
  final AlertTab tab;
  final AlertCategory? category;
  final String? room, device, sensor;
  final Metric? metric;
  final DateTime? from, until;
}

/// Dialogs live outside the workspace subtree. Pass the original navigation
/// callbacks to them, so deep links always reuse the same feed and session.
class AlertScope extends InheritedNotifier<AlertController> {
  const AlertScope({
    super.key,
    required super.notifier,
    required super.child,
    required this.request,
    required this.open,
    required this.room,
    required this.live,
    required this.deviceReadings,
    required this.history,
    required this.preferences,
    required this.health,
    required this.refresh,
  });
  final AlertRequest request;
  final ValueChanged<AlertRequest> open;
  final ValueChanged<String> room;
  final ValueChanged<Finding> live;
  final void Function(String room, String device) deviceReadings;
  final ValueChanged<AlertRecord> history;
  final VoidCallback preferences, refresh, health;
  AlertController get model => notifier!;
  static AlertScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AlertScope>()!;
  @override
  bool updateShouldNotify(AlertScope oldWidget) =>
      request != oldWidget.request || super.updateShouldNotify(oldWidget);
}
