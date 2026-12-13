import 'package:flutter/widgets.dart';

typedef UserProfile = ({String name, String initials, String role});

const UserProfile demoUser = (
  name: 'Alex Morgan',
  initials: 'AM',
  role: 'Administrator',
);

/// One local profile for the shell, pages and dialogs. No credentials or I/O.
class Session extends InheritedWidget {
  const Session({super.key, required this.user, required super.child});

  final UserProfile user;

  static Session of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Session>()!;

  @override
  bool updateShouldNotify(Session oldWidget) => user != oldWidget.user;
}
