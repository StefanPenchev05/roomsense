import 'package:flutter/widgets.dart';
import 'package:roomsense/features/rooms/domain/classroom.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/shared/presentation/strings.dart';

import '../domain/evaluator.dart';
import '../domain/recommendation.dart';

extension EvidenceText on BuildContext {
  String number(int tenths) {
    final text = (tenths / 10).toStringAsFixed(1);
    return display.french ? text.replaceAll('.', ',') : text;
  }

  String points(int tenths) => tr('{0} pts', {'0': number(tenths)});
  String labels(Iterable<String>? items) => items == null
      ? tr('Unknown')
      : items.isEmpty
      ? tr('None')
      : items.map((v) => tr(v)).join(', ');
  String seats(RoomDecision r) => r.room.seats == null
      ? tr('Capacity unknown')
      : tr('{0} seats', {'0': r.room.seats!});
  String whereRoom(RoomDecision r) =>
      r.place.isEmpty ? tr('Location unknown') : r.place;
  String facilities(RoomDecision r) =>
      labels(r.room.facilities?.map((e) => e.label));
  String accessFeatures(RoomDecision r) =>
      labels(r.room.access?.map((e) => e.label));
  String period(TeachingProfile p) {
    final from = p.startsAt, until = p.endsAt;
    if (from == null || until == null) return tr('Choose date and time');
    final end = display.date(from) == display.date(until)
        ? ''
        : '${display.date(until)} ';
    return '${display.date(from)} · ${display.clock(from)} – $end${display.clock(until)}';
  }

  String target(TeachingProfile p, Metric m) {
    final (lo, hi) = p.range(m);
    return lo == null
        ? '≤ ${display.format(m, hi)}'
        : '${display.format(m, lo)} – ${display.format(m, hi)}';
  }

  String measurement(RoomDecision r, Metric m) {
    final v = r.readings[m]!;
    return v.value == null ? tr(v.quality.label) : display.format(m, v.value!);
  }

  String deviation(TeachingProfile p, RoomDecision r, Metric m) {
    final v = r.readings[m]!;
    if (v.value == null) return tr(v.quality.label);
    final diff = p.deviation(m, v.value!);
    if (diff == 0) return tr('Within target');
    if (display.roundedDelta(m, diff) == 0) {
      return tr(diff < 0 ? 'Below target' : 'Above target');
    }
    return tr(diff < 0 ? '{0} below target' : '{0} above target', {
      '0': display.format(m, diff.abs(), difference: true),
    });
  }

  String reason(Recommendation result, RoomDecision r, Stage s) {
    final request = result.request, p = request.profile;
    final pass = r.checks[s] == Verdict.pass;
    final unknown = r.checks[s] == Verdict.unknown;
    return switch (s) {
      Stage.active => tr(
        pass
            ? 'Registered and active'
            : unknown
            ? 'Room status unavailable'
            : 'Room archived',
      ),
      Stage.period => tr(
        pass
            ? 'Available including setup'
            : unknown
            ? 'Schedule unavailable'
            : r.room.schedule == Schedule.middayClosure
            ? 'Overlaps a closure from 12:00 to 14:00 UTC'
            : 'Unavailable for teaching',
      ),
      Stage.seats => tr('{0} · {1} required', {
        '0': seats(r),
        '1': p.targets[Target.capacity]!,
      }),
      Stage.facilities =>
        unknown
            ? tr('Equipment unknown')
            : pass
            ? labels(p.requiredFacilities.map((f) => f.label))
            : tr('Missing {0}', {
                '0': labels(
                  p.requiredFacilities
                      .difference(r.room.facilities!)
                      .map((e) => e.label),
                ),
              }),
      Stage.access =>
        unknown
            ? tr('Accessibility unknown')
            : pass
            ? labels(p.accessibility.map((f) => f.label))
            : tr('Missing {0}', {
                '0': labels(
                  p.accessibility
                      .difference(r.room.access!)
                      .map((e) => e.label),
                ),
              }),
      Stage.location =>
        !request.requireLocation
            ? tr('Any location')
            : pass
            ? r.place
            : tr('{0} · Requires {1}', {'0': whereRoom(r), '1': p.locations}),
      Stage.measurements =>
        pass
            ? tr('All four readings were current')
            : [
                for (final m in Metric.values)
                  if (r.readings[m]!.quality != Quality.current)
                    '${tr(m.label)} · ${tr(r.readings[m]!.quality.label)}',
              ].join(', '),
      Stage.safety =>
        pass
            ? tr('No critical readings in the simulation')
            : unknown
            ? tr('Cannot verify all safety checks')
            : tr('Critical reading · {0}', {
                '0': r.risks
                    .map(
                      (m) =>
                          '${tr(m.label)} ${display.format(m, r.readings[m]!.critical!)}',
                    )
                    .join(', '),
              }),
    };
  }

  String optional(Request request, RoomDecision r) {
    final fits = <String>[], misses = <String>[], unknown = <String>[];
    for (final f in request.profile.preferredFacilities) {
      (r.room.facilities == null
              ? unknown
              : r.room.facilities!.contains(f)
              ? fits
              : misses)
          .add(tr(f.label));
    }
    if (!request.requireLocation && request.locations.isNotEmpty) {
      (r.place.isEmpty
              ? unknown
              : request.matches(r.place)
              ? fits
              : misses)
          .add(tr('Preferred locations'));
    }
    return [
      if (fits.isNotEmpty) tr('Matched · {0}', {'0': fits.join(', ')}),
      if (misses.isNotEmpty) tr('Not matched · {0}', {'0': misses.join(', ')}),
      if (unknown.isNotEmpty)
        tr('Unconfirmed · {0}', {'0': unknown.join(', ')}),
    ].join('   ·   ');
  }

  String strengths(RoomDecision r) {
    final scores = r.compliance.values;
    final best = scores.reduce((a, b) => a > b ? a : b),
        worst = scores.reduce((a, b) => a < b ? a : b);
    String criteria(int v) => labels(
      Metric.values.where((m) => r.compliance[m] == v).map((m) => m.label),
    );
    if (best == worst) {
      return tr(
        best == 1000
            ? 'All four comfort targets met'
            : 'Equal fit across all four criteria',
      );
    }
    return tr('Closest · {0}    Furthest · {1}', {
      '0': criteria(best),
      '1': criteria(worst),
    });
  }
}
