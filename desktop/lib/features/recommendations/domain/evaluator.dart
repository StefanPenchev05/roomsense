import 'package:roomsense/features/rooms/domain/classroom.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/teaching/domain/priorities.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import 'recommendation.dart';

extension ComfortTarget on TeachingProfile {
  (double?, double) range(Metric m) {
    double v(Target t) => targets[t]!.toDouble();
    return switch (m) {
      Metric.temperature => (v(Target.cool), v(Target.warm)),
      Metric.humidity => (v(Target.dry), v(Target.humid)),
      Metric.co2 => (null, v(Target.carbon)),
      Metric.noise => (null, v(Target.sound)),
    };
  }

  double deviation(Metric m, double value) {
    final (low, high) = range(m);
    if (low != null && value < low) return value - low;
    return value > high ? value - high : 0;
  }

  // Illustrative comfort decay only, in native sensor units.
  double scale(Metric m) =>
      m.changeLimit *
      switch (flexibility) {
        Flexibility.close => .5,
        Flexibility.balanced => 1.0,
        Flexibility.flexible => 2.0,
      };

  int compliance(Metric m, double value) {
    final distance = deviation(m, value).abs();
    if (distance == 0) return 1000;
    return (1000 / (1 + distance / scale(m))).round().clamp(0, 999);
  }
}

/// Pure prototype. Decisions use one observation time and one directory revision.
class Evaluator {
  const Evaluator();
  Recommendation evaluate(
    Request request,
    RoomDirectory directory,
    Snapshot data,
    DateTime now,
  ) {
    if (!data.online || !data.apiReady) throw StateError('Offline');
    if (!request.validAt(now)) {
      throw const FormatException('Incomplete request');
    }
    final ahp = PriorityPreview(request.profile.priorities);
    if (!ahp.consistent) throw const FormatException('Conflicting comparisons');
    final byId = {for (final room in data.historyRooms) room.id: room};
    return Recommendation(
      request: request,
      at: now.toUtc(),
      weights: ahp.tenths,
      ratio: ahp.consistencyRatio,
      rooms: [
        for (final entry in directory.entries.entries)
          _assess(
            request,
            directory,
            entry.key,
            entry.value,
            byId[entry.key],
            now,
            ahp.tenths,
          ),
      ],
    );
  }

  RoomDecision _assess(
    Request request,
    RoomDirectory directory,
    String id,
    RoomInfo info,
    Room? source,
    DateTime now,
    Map<Metric, int> weights,
  ) {
    final p = request.profile;
    final room = directory.classrooms[id] ?? const Classroom();
    final place = info.location.trim().isNotEmpty
        ? info.location.trim()
        : info.code.trim();
    final readings = {for (final m in Metric.values) m: _read(source, m, now)};
    Verdict check(bool? value) => switch (value) {
      true => Verdict.pass,
      false => Verdict.fail,
      null => Verdict.unknown,
    };
    final measured = readings.values.every((r) => r.quality == Quality.current);
    final checks = {
      Stage.active: check(
        directory.archived.contains(id) || source?.archived == true
            ? false
            : source == null
            ? null
            : true,
      ),
      Stage.period: check(room.available(p.availableFrom!, p.endsAt!)),
      Stage.seats: check(
        room.seats == null ? null : room.seats! >= p.targets[Target.capacity]!,
      ),
      Stage.facilities: check(
        p.requiredFacilities.isEmpty
            ? true
            : room.facilities?.containsAll(p.requiredFacilities),
      ),
      Stage.access: check(
        p.accessibility.isEmpty
            ? true
            : room.access?.containsAll(p.accessibility),
      ),
      Stage.location: check(
        !request.requireLocation
            ? true
            : place.isEmpty
            ? null
            : request.matches(place),
      ),
      Stage.measurements: measured ? Verdict.pass : Verdict.unknown,
      Stage.safety: readings.values.any((r) => r.critical != null)
          ? Verdict.fail
          : measured
          ? Verdict.pass
          : Verdict.unknown,
    };
    final scores = <Metric, int>{}, points = <Metric, int>{};
    if (checks.values.every((v) => v == Verdict.pass)) {
      for (final m in Metric.values) {
        final score = p.compliance(m, readings[m]!.value!);
        scores[m] = score;
        points[m] = (weights[m]! * score / 1000).round();
      }
    }
    return RoomDecision(
      id: id,
      name: info.name,
      place: place,
      room: room,
      checks: checks,
      readings: readings,
      compliance: scores,
      points: points,
    );
  }

  Reading _read(Room? room, Metric m, DateTime now) {
    final channels = room?.current(m).toList() ?? [];
    if (channels.isEmpty) return const Reading(Quality.missing, null);
    DateTime? oldest;
    double sum = 0;
    double? critical;
    Quality? problem;
    DateTime? problemAt;
    for (final s in channels) {
      final time = s.lastReading;
      final v = s.values.lastOrNull;
      final quality = switch (s.availability(now)) {
        Availability.failed => Quality.failed,
        Availability.outdated => Quality.old,
        _ when s.device.linkAt(now) != LinkState.online => Quality.offline,
        _ when time == null || v == null => Quality.missing,
        _
            when !v.isFinite ||
                time.isAfter(now) ||
                !s.assignedAt(time) ||
                m == Metric.humidity && (v < 0 || v > 100) ||
                !m.twoSided && v < 0 =>
          Quality.invalid,
        _ => Quality.current,
      };
      if (quality != Quality.current) {
        if (problem == null) {
          problem = quality;
          problemAt = time;
        }
        continue;
      }
      if (oldest == null || time!.isBefore(oldest)) oldest = time;
      sum += v!;
      // Reuse the non-editable demo bands, independent of room alert overrides.
      if (m.evaluate(v) == Condition.critical) critical ??= v;
    }
    if (problem != null) {
      return Reading(problem, problemAt?.toUtc(), critical: critical);
    }
    final mean = sum / channels.length;
    return Reading(
      Quality.current,
      oldest!.toUtc(),
      value: mean,
      critical: critical,
      sources: channels.length,
    );
  }
}
