import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/priorities.dart';
import '../domain/teaching_profile.dart';

/// Holds partially typed values only while an editor is open. Untouched
/// values retain their original precision across display-unit changes.
class ProfileDraft {
  ProfileDraft(
    this.base,
    this.display, {
    required this.id,
    required this.name,
  }) {
    description = base.description;
    locations = base.locations;
    requiredFacilities.addAll(base.requiredFacilities);
    preferred.addAll(base.preferredFacilities);
    accessibility.addAll(base.accessibility);
    startsAt = base.startsAt;
    setup = base.setupMinutes;
    requireAvailability = base.requireAvailability;
    choices.addAll(base.priorities.choices);
    flexibility = base.flexibility;
    for (final t in Target.values) {
      initial[t] = _format(t, base.targets[t]!);
      inputs[t] = initial[t]!;
    }
  }
  final TeachingProfile base;
  final DisplayFormat display;
  final int id;
  String name;
  late String description, locations;
  late Flexibility flexibility;
  final requiredFacilities = <Facility>{};
  final preferred = <Facility>{};
  final accessibility = <Accessibility>{};
  final choices = <Comparison, int>{};
  final initial = <Target, String>{};
  final inputs = <Target, String>{};
  DateTime? startsAt;
  int setup = 0;
  late bool requireAvailability;
  bool get fahrenheit => display.unit(Metric.temperature) == '°F';

  String _format(Target target, num value) {
    final v = target.temperature
        ? display.convert(Metric.temperature, value.toDouble())
        : value;
    final text = v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    return display.french ? text.replaceAll('.', ',') : text;
  }

  String unit(Target t) => switch (t) {
    Target.cool || Target.warm => display.unit(Metric.temperature),
    Target.dry || Target.humid => Metric.humidity.unit,
    Target.carbon => Metric.co2.unit,
    Target.sound => Metric.noise.unit,
    _ => '',
  };

  void resetComfort() {
    for (final t in Target.values.where((t) => !t.whole)) {
      inputs[t] = _format(t, TeachingProfile.defaults[t]!);
    }
    flexibility = Flexibility.balanced;
  }

  void resetAll() {
    resetComfort();
    for (final t in Target.values.where((t) => t.whole)) {
      inputs[t] = _format(t, TeachingProfile.defaults[t]!);
    }
    choices.clear();
    requiredFacilities.clear();
    preferred.clear();
    accessibility.clear();
    locations = '';
    startsAt = null;
    setup = 0;
    requireAvailability = true;
  }

  num? _parse(Target target) {
    if (inputs[target] == initial[target]) return base.targets[target];
    final text = inputs[target]!.trim().replaceAll(',', '.');
    if (target.whole) {
      return RegExp(r'^\d+$').hasMatch(text) ? int.tryParse(text) : null;
    }
    if (!RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(text)) return null;
    final value = double.tryParse(text);
    if (value == null) return null;
    return target.temperature && fahrenheit ? (value - 32) / 1.8 : value;
  }

  Map<Target, num> get parsed => {
    for (final target in Target.values)
      if (_parse(target) case final value? when target.accepts(value))
        target: value,
  };
  String? error(Target t) {
    final values = parsed;
    if (!values.containsKey(t)) {
      return '${_format(t, t.min)} – ${_format(t, t.max)} ${unit(t)}'.trim();
    }
    return TeachingProfile.conflicts(values)[t];
  }

  String? nameError(TeachingBook book) =>
      TeachingProfile.nameError(name.trim()) ??
      (book.duplicateName(name.trim(), id)
          ? 'Choose a different profile name.'
          : null);

  TeachingProfile build() => TeachingProfile(
    id: id,
    name: name.trim(),
    description: description.trim(),
    targets: parsed,
    flexibility: flexibility,
    locations: locations.trim(),
    requiredFacilities: requiredFacilities,
    preferredFacilities: preferred,
    accessibility: accessibility,
    startsAt: startsAt,
    setupMinutes: setup,
    requireAvailability: requireAvailability,
    priorities: Priorities(choices),
  );
}
