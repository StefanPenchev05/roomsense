import 'package:flutter/widgets.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';

/// Shell-owned actions. Clearing calculated chart data never clears telemetry.
class SettingsServices extends InheritedWidget {
  const SettingsServices({
    super.key,
    required this.feed,
    required this.openProfile,
    required this.openTeaching,
    required this.clearCache,
    required this.cachedPlots,
    required this.resetSimulation,
    required this.testConnection,
    required super.child,
  });
  final TelemetryFeed feed;
  final VoidCallback openProfile;
  final VoidCallback openTeaching;
  final VoidCallback clearCache;
  final int Function() cachedPlots;
  final VoidCallback? resetSimulation;
  final Future<String?> Function(String, int) testConnection;

  static SettingsServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsServices>()!;
  @override
  bool updateShouldNotify(SettingsServices oldWidget) => oldWidget.feed != feed;
}
