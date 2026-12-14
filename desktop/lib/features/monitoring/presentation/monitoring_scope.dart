import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:flutter/widgets.dart';

import 'monitoring_controller.dart';

class MonitoringScope extends InheritedWidget {
  const MonitoringScope({
    super.key,
    required this.controller,
    required this.history,
    required this.live,
    required super.child,
  });
  final MonitoringController controller;
  final void Function(Metric metric, Set<String> rooms) history;
  final VoidCallback live;

  static MonitoringScope? links(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MonitoringScope>();

  static MonitoringController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MonitoringScope>()!.controller;

  @override
  bool updateShouldNotify(MonitoringScope oldWidget) =>
      controller != oldWidget.controller;
}
