import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

/// Rolling windows follow the last successful acquisition. Calendar days
/// include local midnight and exclude midnight on the following day.
class HistoryRange {
  const HistoryRange.rolling(Period this.period) : days = null;
  const HistoryRange.calendar(DateTime first, DateTime last)
    : days = (first, last),
      period = null;

  final Period? period;
  final (DateTime, DateTime)? days;

  ({DateTime start, DateTime end}) resolve(
    DateTime latest, [
    DisplayFormat display = const DisplayFormat(Preferences()),
  ]) {
    if (days != null) {
      final (first, last) = days!;
      final nextDay = display.midnight(last, offset: 1);
      return (
        start: display.midnight(first),
        end: nextDay.isAfter(latest)
            ? latest
            : nextDay.subtract(const Duration(microseconds: 1)),
      );
    }
    return (start: latest.subtract(period!.duration), end: latest);
  }
}

enum Resolution {
  samples('Raw readings', Duration.zero),
  halfHour('30 min mean', Duration(minutes: 30)),
  hour('Hourly mean', Duration(hours: 1)),
  sixHours('6 hour mean', Duration(hours: 6));

  const Resolution(this.label, this.interval);
  final String label;
  final Duration interval;
}
