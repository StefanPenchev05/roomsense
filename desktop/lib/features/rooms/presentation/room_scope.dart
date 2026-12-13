import 'package:flutter/widgets.dart';

import '../application/room_service.dart';

class RoomScope extends InheritedWidget {
  const RoomScope({
    super.key,
    required this.service,
    required this.selected,
    required this.open,
    required this.resumeSimulation,
    required this.live,
    required this.history,
    required super.child,
  });
  final RoomService? service;
  final String? selected;
  final Future<void> Function()? resumeSimulation;
  final ValueChanged<String?> open;
  final ValueChanged<String> live;
  final ValueChanged<Set<String>> history;
  static RoomScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RoomScope>()!;
  @override
  bool updateShouldNotify(RoomScope oldWidget) =>
      selected != oldWidget.selected ||
      resumeSimulation != oldWidget.resumeSimulation ||
      service != oldWidget.service;
}
