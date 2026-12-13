import 'package:flutter/widgets.dart';

import '../domain/display_format.dart';
import '../domain/preferences.dart';
import 'settings_controller.dart';

export '../domain/display_format.dart';
export '../domain/preferences.dart';

class SettingsScope extends InheritedWidget {
  const SettingsScope({
    super.key,
    required this.controller,
    required this.display,
    required super.child,
  });
  final SettingsController controller;
  final DisplayFormat display;

  @override
  bool updateShouldNotify(SettingsScope oldWidget) =>
      oldWidget.display != display || oldWidget.controller != controller;
}

extension SettingsContext on BuildContext {
  SettingsScope? get _scope =>
      dependOnInheritedWidgetOfExactType<SettingsScope>();
  SettingsController get settings => _scope!.controller;
  DisplayFormat get display =>
      _scope?.display ?? const DisplayFormat(Preferences());
  Preferences get prefs => display.preferences;
}
