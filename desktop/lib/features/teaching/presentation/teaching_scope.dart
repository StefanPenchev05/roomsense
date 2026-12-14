import 'package:flutter/widgets.dart';

import '../application/teaching_session.dart';

class TeachingScope extends InheritedWidget {
  const TeachingScope({super.key, required this.session, required super.child});
  final TeachingSession session;
  static TeachingSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TeachingScope>()!.session;
  @override
  bool updateShouldNotify(TeachingScope oldWidget) =>
      oldWidget.session != session;
}
