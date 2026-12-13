import 'package:flutter/widgets.dart';

import 'monitoring_controller.dart';

class MonitoringScope extends InheritedWidget {
  const MonitoringScope({
    super.key,
    required this.controller,
    required super.child,
  });
  final MonitoringController controller;

  static MonitoringController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MonitoringScope>()!.controller;

  @override
  bool updateShouldNotify(MonitoringScope oldWidget) =>
      controller != oldWidget.controller;
}
