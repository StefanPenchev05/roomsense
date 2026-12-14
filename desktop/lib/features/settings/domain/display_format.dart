import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'preferences.dart';

/// All calculations and threshold checks remain in the sensor's native units.
class DisplayFormat {
  const DisplayFormat(
    this.preferences, {
    this.systemLocale = 'en_GB',
    this.system24 = false,
    this.french = false,
  });
  final Preferences preferences;
  final String systemLocale;
  final bool system24;
  final bool french;
  static final _locations = _loadZones();
  static Map<String, tz.Location> _loadZones() {
    zones.initializeTimeZones();
    return tz.timeZoneDatabase.locations;
  }

  tz.Location? get _location {
    final zone = preferences.get(Pref.zone);
    if (zone == 'system') return null;
    return zone == 'UTC' ? tz.UTC : _locations[zone];
  }

  DateTime local(DateTime instant) {
    final zone = _location;
    return zone == null ? instant.toLocal() : tz.TZDateTime.from(instant, zone);
  }

  /// Resolve selected calendar days in the chosen zone, including DST changes.
  DateTime midnight(DateTime day, {int offset = 0}) {
    final zone = _location;
    return zone == null
        ? DateTime(day.year, day.month, day.day + offset)
        : tz.TZDateTime(zone, day.year, day.month, day.day + offset);
  }

  DateTime timeOn(DateTime day, int hour, int minute) {
    final zone = _location;
    return zone == null
        ? DateTime(day.year, day.month, day.day, hour, minute)
        : tz.TZDateTime(zone, day.year, day.month, day.day, hour, minute);
  }

  String unit(Metric metric) => metric == Metric.temperature
      ? preferences.get(Pref.temperature)
      : metric.unit;
  int digits(Metric metric, [int? fallback]) {
    final precision = preferences.get(Pref.decimals);
    return precision == -1 ? fallback ?? metric.decimals : precision;
  }

  double convert(Metric metric, double value, {bool difference = false}) =>
      unit(metric) == '°F' ? value * 1.8 + (difference ? 0 : 32) : value;

  double roundedDelta(Metric metric, double value, {int? fallback}) =>
      double.parse(
        convert(
          metric,
          value,
          difference: true,
        ).toStringAsFixed(digits(metric, fallback)),
      );

  String percent(double value) {
    final text = value.toStringAsFixed(1);
    return french ? "${text.replaceAll('.', ',')} %" : '$text%';
  }

  String format(
    Metric metric,
    double value, {
    bool units = true,
    bool difference = false,
    int? fallback,
    bool numeric = false,
    bool signed = false,
  }) {
    final result = convert(metric, value, difference: difference);
    var text = result.toStringAsFixed(digits(metric, fallback));
    if (text.startsWith('-') && double.parse(text) == 0) {
      text = text.substring(1);
    }
    if (signed && double.parse(text) > 0) text = '+$text';
    if (french && !numeric) text = text.replaceAll('.', ',');
    if (!units) return text;
    final space = metric == Metric.noise || metric == Metric.co2 ? ' ' : '';
    return '$text$space${unit(metric)}';
  }

  String _pattern(bool time) {
    try {
      return (time ? DateFormat.jm(systemLocale) : DateFormat.yMd(systemLocale))
          .pattern!;
    } catch (_) {
      return time ? 'HH:mm' : 'dd/MM/yyyy';
    }
  }

  bool get use24 => switch (preferences.get(Pref.time)) {
    '24' => true,
    '12' => false,
    _ => system24 || _pattern(true).contains('H'),
  };
  String date(DateTime instant, {bool short = false}) {
    final style = preferences.get(Pref.date);
    final pattern = style == 'system' ? _pattern(false) : style;
    final form = short
        ? pattern.replaceAll(RegExp(r'[^dM]?y+[^dM]?'), '')
        : pattern;
    return DateFormat(form, 'en').format(local(instant));
  }

  String clock(DateTime instant, {bool seconds = false}) {
    final value = local(instant);
    final hour = use24 ? value.hour : (value.hour + 11) % 12 + 1;
    String part(int n) => n.toString().padLeft(2, '0');
    final suffix = use24
        ? ''
        : value.hour < 12
        ? ' AM'
        : ' PM';
    return '${use24 ? part(hour) : hour}:${part(value.minute)}${seconds ? ':${part(value.second)}' : ''}$suffix';
  }

  String timestamp(DateTime instant) =>
      '${date(instant)} · ${clock(instant, seconds: true)}';
}
