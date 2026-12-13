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

  ({DateTime start, DateTime end}) resolve(DateTime latest) {
    if (days != null) {
      final (first, last) = days!;
      final nextDay = DateTime(last.year, last.month, last.day + 1);
      return (
        start: DateTime(first.year, first.month, first.day),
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
