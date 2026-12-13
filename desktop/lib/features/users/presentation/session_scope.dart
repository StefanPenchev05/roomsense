import 'package:flutter/widgets.dart';

import '../application/user_session.dart';

/// Exposes the same session to the shell, pages and dialogs.
class SessionScope extends InheritedWidget {
  const SessionScope({super.key, required this.session, required super.child});

  final UserSession session;

  static UserSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()!.session;

  @override
  bool updateShouldNotify(SessionScope oldWidget) =>
      session != oldWidget.session;
}
