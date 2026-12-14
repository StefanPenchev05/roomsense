import 'package:roomsense/features/rooms/domain/classroom.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

enum Stage {
  active('Active room'),
  period('Available for the full period'),
  seats('Seating capacity'),
  facilities('Required equipment'),
  access('Accessibility requirements'),
  location('Required location'),
  measurements('Current measurements'),
  safety('Mandatory safety check');

  const Stage(this.label);
  final String label;
}

enum Verdict {
  pass('Passed'),
  fail('Failed'),
  unknown('Unconfirmed');

  const Verdict(this.label);
  final String label;
}

enum Quality {
  current('Current'),
  missing('Missing reading'),
  failed('Sensor failure'),
  old('Outdated reading'),
  invalid('Invalid reading'),
  offline('Device offline');

  const Quality(this.label);
  final String label;
}

/// Evidence and points are frozen at evaluation. No references to live rooms.
class Reading {
  const Reading(
    this.quality,
    this.at, {
    this.value,
    this.critical,
    this.sources = 0,
  });
  final Quality quality;
  final DateTime? at;
  final double? value;
  // A single critical channel must not disappear into a room average.
  final double? critical;
  final int sources;
}

class Request {
  const Request(this.profile, {this.requireLocation = false});
  final TeachingProfile profile;
  final bool requireLocation;
  List<String> get locations => profile.locations
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  bool matches(String place) =>
      locations.any((s) => s.toLowerCase() == place.trim().toLowerCase());
  bool get complete =>
      profile.valid &&
      profile.startsAt != null &&
      (!requireLocation || locations.isNotEmpty);
  bool validAt(DateTime now) =>
      complete &&
      profile.startsAt!.isAfter(now) &&
      !profile.availableFrom!.isBefore(now);
}

class RoomDecision {
  RoomDecision({
    required this.id,
    required this.name,
    required this.place,
    required Classroom room,
    required Map<Stage, Verdict> checks,
    required Map<Metric, Reading> readings,
    required Map<Metric, int> compliance,
    required Map<Metric, int> points,
  }) : room = Classroom(
         seats: room.seats,
         schedule: room.schedule,
         facilities: room.facilities == null
             ? null
             : Set.unmodifiable(room.facilities!),
         access: room.access == null ? null : Set.unmodifiable(room.access!),
       ),
       checks = Map.unmodifiable(checks),
       readings = Map.unmodifiable(readings),
       compliance = Map.unmodifiable(compliance),
       points = Map.unmodifiable(points);
  final String id, name, place;
  final Classroom room;
  final Map<Stage, Verdict> checks;
  final Map<Metric, Reading> readings;
  // Tenths of a percent and tenths of a point.
  final Map<Metric, int> compliance, points;
  bool get eligible => Stage.values.every((s) => checks[s] == Verdict.pass);
  int? get score =>
      eligible ? points.values.fold<int>(0, (a, b) => a + b) : null;
  Iterable<Stage> get problems =>
      Stage.values.where((s) => checks[s] != Verdict.pass);
  Iterable<Metric> get risks =>
      Metric.values.where((m) => readings[m]!.critical != null);
}

class Recommendation {
  Recommendation({
    required this.request,
    required this.at,
    required this.ratio,
    required Map<Metric, int> weights,
    required List<RoomDecision> rooms,
  }) : weights = Map.unmodifiable(weights),
       rooms = List.unmodifiable(rooms);
  final Request request;
  final DateTime at;
  final double ratio;
  final Map<Metric, int> weights;
  final List<RoomDecision> rooms;
  late final List<RoomDecision> ranked = List.unmodifiable(
    rooms.where((r) => r.eligible).toList()..sort((a, b) {
      final order = b.score!.compareTo(a.score!);
      return order == 0 ? a.id.compareTo(b.id) : order;
    }),
  );
  late final List<RoomDecision> excluded = List.unmodifiable(
    rooms.where((r) => !r.eligible),
  );
  int rank(RoomDecision room) =>
      ranked.indexWhere((r) => r.score == room.score) + 1;
  bool tied(RoomDecision room) =>
      ranked.where((r) => r.score == room.score).length > 1;

  /// A room leaves the tree once, even when it fails several checks.
  Iterable<RoomDecision> entering(Stage stage) => rooms.where(
    (r) => Stage.values
        .take(stage.index)
        .every((s) => r.checks[s] == Verdict.pass),
  );

  Iterable<DateTime> get expirations sync* {
    for (final room in rooms) {
      for (final v in room.readings.values) {
        if (v.quality == Quality.current && v.at != null) {
          yield v.at!.add(staleAfter);
        }
      }
    }
  }

  bool expired(DateTime now) =>
      !request.validAt(now) || expirations.any((end) => !end.isAfter(now));
}

abstract interface class RecommendationStore {
  Future<List<Recommendation>> read(String owner);
  Future<void> write(
    String owner,
    List<Recommendation> rows, {
    required void Function() checkAccess,
  });
}
