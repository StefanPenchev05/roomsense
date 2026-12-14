import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:roomsense/features/rooms/domain/classroom.dart';
import 'package:roomsense/features/teaching/infrastructure/teaching_store.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';

import '../domain/recommendation.dart';

class MemoryRecommendationStore implements RecommendationStore {
  final _saved = <String, List<Recommendation>>{};
  @override
  Future<List<Recommendation>> read(String owner) async =>
      _saved[owner] ?? const [];
  @override
  Future<void> write(
    String owner,
    List<Recommendation> rows, {
    required void Function() checkAccess,
  }) async {
    checkAccess();
    _saved[owner] = List.unmodifiable(rows);
  }
}

/// Save the evaluated observations and outcomes, not references into a changing
/// directory or a profile ID that could later be edited or deleted.
class LocalRecommendationStore implements RecommendationStore {
  LocalRecommendationStore({this.directory = getApplicationSupportDirectory});
  final Future<Directory> Function() directory;
  Future<File> _file(String owner) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(owner)) {
      throw const FormatException();
    }
    return File(
      '${(await directory()).path}/roomsense-recommendations-$owner.json',
    );
  }

  @override
  Future<List<Recommendation>> read(String owner) async {
    final file = await _file(owner);
    if (!await file.exists()) return [];
    final data = jsonDecode(await file.readAsString());
    if (data is! Map ||
        data['version'] != 1 ||
        data['owner'] != owner ||
        data['history'] is! List) {
      throw const FormatException();
    }
    try {
      return [for (final row in data['history'] as List) _decode(row)];
    } on TypeError {
      throw const FormatException();
    } on ArgumentError {
      throw const FormatException();
    }
  }

  Recommendation _decode(Map row) {
    final request = Request(
      TeachingProfileCodec.decode(row['profile']),
      requireLocation: row['location'],
    );
    final weights = {
      for (final m in Metric.values) m: row['weights'][m.name] as int,
    };
    final ratio = (row['ratio'] as num).toDouble();
    if (!request.complete ||
        !ratio.isFinite ||
        ratio < 0 ||
        ratio > .10 ||
        weights.values.any((w) => w < 0) ||
        weights.values.reduce((a, b) => a + b) != 1000) {
      throw const FormatException();
    }
    return Recommendation(
      request: request,
      at: DateTime.parse(row['at']),
      weights: weights,
      ratio: ratio,
      rooms: [for (final room in row['rooms'] as List) _room(room, weights)],
    );
  }

  RoomDecision _room(Map data, Map<Metric, int> weights) {
    final checks = {
      for (final s in Stage.values)
        s: Verdict.values.byName(data['checks'][s.name]),
    };
    final readings = <Metric, Reading>{},
        compliance = <Metric, int>{},
        points = <Metric, int>{};
    for (final m in Metric.values) {
      final v = data['readings'][m.name];
      final t = v['at'];
      final reading = Reading(
        Quality.values.byName(v['quality']),
        t == null ? null : DateTime.parse(t),
        value: (v['value'] as num?)?.toDouble(),
        critical: (v['critical'] as num?)?.toDouble(),
        sources: v['sources'],
      );
      readings[m] = reading;
      if (checks.values.every((c) => c == Verdict.pass)) {
        final score = v['score'] as int;
        if (reading.quality != Quality.current ||
            reading.at == null ||
            reading.value?.isFinite != true ||
            reading.critical != null ||
            score < 0 ||
            score > 1000 ||
            v['points'] != (score * weights[m]! / 1000).round()) {
          throw const FormatException();
        }
        compliance[m] = score;
        points[m] = v['points'];
      }
    }
    return RoomDecision(
      id: data['id'],
      name: data['name'],
      place: data['place'],
      checks: checks,
      readings: readings,
      compliance: compliance,
      points: points,
      room: Classroom(
        seats: data['seats'],
        schedule: Schedule.values.byName(data['schedule']),
        facilities: data['facilities'] == null
            ? null
            : Set.unmodifiable([
                for (final f in data['facilities'] as List)
                  Facility.values.byName(f),
              ]),
        access: data['access'] == null
            ? null
            : Set.unmodifiable([
                for (final a in data['access'] as List)
                  Accessibility.values.byName(a),
              ]),
      ),
    );
  }

  Map<String, Object?> _encode(Recommendation result) => {
    'profile': TeachingProfileCodec.encode(result.request.profile),
    'location': result.request.requireLocation,
    'at': result.at.toIso8601String(),
    'ratio': result.ratio,
    'weights': {for (final m in Metric.values) m.name: result.weights[m]},
    'rooms': [
      for (final r in result.rooms)
        {
          'id': r.id,
          'name': r.name,
          'place': r.place,
          'seats': r.room.seats,
          'schedule': r.room.schedule.name,
          'facilities': r.room.facilities?.map((e) => e.name).toList(),
          'access': r.room.access?.map((e) => e.name).toList(),
          'checks': {for (final s in Stage.values) s.name: r.checks[s]!.name},
          'readings': {
            for (final e in r.readings.entries)
              e.key.name: {
                'quality': e.value.quality.name,
                'at': e.value.at?.toIso8601String(),
                'value': e.value.value,
                'critical': e.value.critical,
                'sources': e.value.sources,
                'score': r.compliance[e.key],
                'points': r.points[e.key],
              },
          },
        },
    ],
  };

  @override
  Future<void> write(
    String owner,
    List<Recommendation> rows, {
    required void Function() checkAccess,
  }) async {
    final file = await _file(owner);
    await file.parent.create(recursive: true);
    final tmp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await tmp.writeAsString(
        jsonEncode({
          'version': 1,
          'owner': owner,
          'history': rows.map(_encode).toList(),
        }),
        flush: true,
      );
      checkAccess();
      await tmp.rename(file.path);
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }
}
