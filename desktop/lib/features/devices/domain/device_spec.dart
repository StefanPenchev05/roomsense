import 'package:roomsense/features/telemetry/domain/environment.dart';

/// The simulator assigns a stable ID on registration. Changing a device's
/// channels later would change the meaning of its recorded measurements.
class DeviceSpec {
  DeviceSpec(this.name, Set<Metric> metrics)
    : metrics = Set.unmodifiable(metrics);
  final String name;
  final Set<Metric> metrics;

  String? get error {
    if (name.isEmpty ||
        name.trim() != name ||
        name.length > 48 ||
        RegExp(r'[\x00-\x1f]').hasMatch(name)) {
      return 'Enter a device name of up to 48 characters.';
    }
    if (metrics.isEmpty) return 'Select at least one measurement.';
    return null;
  }
}
