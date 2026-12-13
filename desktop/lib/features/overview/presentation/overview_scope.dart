import 'package:flutter/widgets.dart';

import 'overview_controller.dart';

enum OverviewDestination {
  monitoring,
  analytics,
  rooms,
  devices,
  alerts,
  health,
}

class OverviewScope extends InheritedWidget {
  const OverviewScope({
    super.key,
    required this.controller,
    required this.open,
    required this.refresh,
    required super.child,
  });

  final OverviewController controller;
  final VoidCallback refresh;
  final ValueChanged<OverviewDestination> open;

  static OverviewScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OverviewScope>()!;

  @override
  bool updateShouldNotify(OverviewScope oldWidget) =>
      controller != oldWidget.controller ||
      open != oldWidget.open ||
      refresh != oldWidget.refresh;
}
