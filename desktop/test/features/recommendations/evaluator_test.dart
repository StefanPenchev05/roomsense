import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/recommendations/application/recommendation_session.dart';
import 'package:roomsense/features/recommendations/domain/evaluator.dart';
import 'package:roomsense/features/recommendations/domain/recommendation.dart';
import 'package:roomsense/features/recommendations/infrastructure/recommendation_store.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/teaching/domain/priorities.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/users/domain/access.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

class _Delayed extends MemoryRecommendationStore {
  final ready = Completer<void>();
  @override
  Future<void> write(
    String owner,
    List<Recommendation> rows, {
    required void Function() checkAccess,
  }) async {
    await ready.future;
    await super.write(owner, rows, checkAccess: checkAccess);
  }
}

void main() {
  final now = DateTime.utc(2027, 1, 1, 8);
  final lesson = DateTime.utc(2027, 1, 2, 9);
  late Snapshot data;
  late RoomDirectory directory;
  final request = Request(
    TeachingProfile(
      id: 1,
      name: 'Seminar',
      startsAt: lesson,
      preferredFacilities: {Facility.video},
      priorities: Priorities({
        Comparison.climate: 1,
        Comparison.air: 1,
        Comparison.sound: 1,
      }),
    ),
  );
  Recommendation run({
    Request? input,
    Snapshot? snapshot,
    RoomDirectory? rooms,
    DateTime? time,
  }) => const Evaluator().evaluate(
    input ?? request,
    rooms ?? directory,
    snapshot ?? data,
    time ?? now,
  );
  setUp(() async {
    final source = SimulatedTelemetryRepository(clock: () => now)
      ..scenario = Scenario.normal;
    data = await source.fetch();
    directory = source.management.directory;
  });
  test('AHP weights, displayed contributions, optional features and decision counts reconcile', () {
    final result = run();
    expect(result.weights, PriorityPreview(request.profile.priorities).tenths);
    expect(result.weights[Metric.temperature], 500);
    expect(result.weights.values.reduce((a, b) => a + b), 1000);
    expect(result.ranked, hasLength(4));
    expect(result.excluded.map((r) => r.id), ['room-2', 'room-6']);
    expect(
      result.excluded.every((r) => r.score == null && r.points.isEmpty),
      isTrue,
    );
    for (final r in result.ranked) {
      expect(r.score, inInclusiveRange(0, 1000));
      expect(r.score, r.points.values.reduce((a, b) => a + b));
      for (final m in Metric.values) {
        expect(
          r.readings[m]!.value,
          data.rooms.firstWhere((e) => e.id == r.id).value(m, now),
        );
        expect(
          r.points[m],
          (r.compliance[m]! * result.weights[m]! / 1000).round(),
        );
      }
    }
    expect(result.ranked.map((r) => r.id), run().ranked.map((r) => r.id));
    expect(result.ranked.map((r) => r.score), run().ranked.map((r) => r.score));
    final exits = [
      for (final s in Stage.values)
        for (final r in result.entering(s))
          if (r.checks[s] != Verdict.pass) r,
    ];
    expect(exits, unorderedEquals(result.excluded));
    expect(result.expired(now.add(staleAfter)), isTrue);
  });
  test(
    'equal scores tie with a stable secondary ID and scores follow flexibility',
    () {
      final profile = TeachingProfile(
        id: 1,
        name: 'Equal',
        startsAt: lesson,
        targets: {
          ...TeachingProfile.defaults,
          Target.cool: 10,
          Target.dry: 20,
          Target.warm: 30,
          Target.sound: 70,
          Target.carbon: 1300,
        },
      );
      final result = run(input: Request(profile));
      expect(result.ranked.map((r) => r.id), [
        'room-1',
        'room-3',
        'room-4',
        'room-5',
      ]);
      expect(result.ranked.map(result.rank), everyElement(1));
      expect(result.ranked.map((r) => r.score), everyElement(1000));
      final scores = Flexibility.values.map(
        (f) => TeachingProfile(
          id: 1,
          name: 'Test',
          flexibility: f,
        ).compliance(Metric.co2, 1100),
      );
      expect(scores, [333, 500, 667]);
    },
  );
  test('mandatory location, equipment, accessibility, archive and missing inventory are independent gates', () {
    final p = TeachingProfile(
      id: 1,
      name: 'Lab',
      startsAt: lesson,
      locations: 'B-204',
      requireAvailability: false,
      requiredFacilities: {Facility.computers},
      accessibility: {Accessibility.stepFree},
    );
    final result = run(input: Request(p, requireLocation: true));
    expect(result.ranked.single.id, 'room-3');
    final unknown = result.rooms[1];
    expect(unknown.checks[Stage.period], Verdict.unknown);
    expect(unknown.checks[Stage.location], Verdict.fail);
    expect(result.rooms.last.checks[Stage.seats], Verdict.fail);
    expect(result.rooms.last.checks[Stage.facilities], Verdict.unknown);
    expect(result.rooms.last.checks[Stage.access], Verdict.unknown);
    expect(result.rooms.first.checks[Stage.facilities], Verdict.fail);
    directory.archived.add('room-3');
    expect(run(input: Request(p)).ranked, isEmpty);
    expect(run().rooms[2].checks[Stage.active], Verdict.fail);
  });
  test('calendar boundaries are half open and include setup and the complete teaching duration', () {
    Recommendation at(int hour, {int setup = 0, int minutes = 60}) => run(
      input: Request(
        TeachingProfile(
          id: 1,
          name: 'Long',
          startsAt: DateTime.utc(2027, 1, 2, hour),
          setupMinutes: setup,
          targets: {...TeachingProfile.defaults, Target.duration: minutes},
        ),
      ),
    );
    expect(at(11).rooms.first.eligible, isTrue);
    expect(at(11, minutes: 61).rooms.first.checks[Stage.period], Verdict.fail);
    expect(at(14).rooms.first.eligible, isTrue);
    expect(at(14, setup: 15).rooms.first.checks[Stage.period], Verdict.fail);
    expect(at(23, minutes: 1440).rooms.first.eligible, isFalse);
  });
  test('incomplete, expired, conflicting or unavailable inputs cannot produce scores', () {
    for (final p in [
      TeachingProfile(id: 1, name: 'No time'),
      TeachingProfile(id: 1, name: 'Past', startsAt: now),
      TeachingProfile(id: 1, name: 'Incomplete', targets: {}, startsAt: lesson),
      TeachingProfile(
        id: 1,
        name: 'Conflict',
        startsAt: lesson,
        priorities: Priorities({
          Comparison.climate: 4,
          Comparison.moistureAir: 4,
          Comparison.air: -4,
        }),
      ),
    ]) {
      expect(() => run(input: Request(p)), throwsFormatException);
    }
    expect(
      () => run(snapshot: data.withInfrastructure({SystemFault.server}, null)),
      throwsStateError,
    );
  });
  test('missing, future, stale, invalid, failed and offline readings produce no score', () {
    final source = data.rooms.first;
    for (final (value, at, issue) in <(double?, DateTime, Quality)>[
      (null, now, Quality.missing),
      (double.nan, now, Quality.invalid),
      (1, now.add(const Duration(seconds: 1)), Quality.invalid),
      (1, now.subtract(staleAfter), Quality.old),
      (1, now, Quality.failed),
      (1, now, Quality.offline),
    ]) {
      const metric = Metric.humidity;
      final sensor = source.sensors[metric]!;
      source.history[metric] = [
        SensorSeries(
          device: Device(
            sensor.device.id,
            connected: issue != Quality.offline,
            lastSeen: now,
          ),
          values: [value],
          lastReading: at,
          failed: issue == Quality.failed,
        ),
      ];
      final room = run().rooms.first;
      expect(room.readings[metric]!.quality, issue);
      expect(room.score, isNull);
      expect(room.checks[Stage.safety], Verdict.unknown);
    }
  });
  test('critical channel cannot be averaged away or overridden by preferences, weights or room alerts', () {
    final room = data.rooms.first;
    const metric = Metric.co2;
    room.history[metric] = [
      for (final value in [600.0, 1550.0])
        SensorSeries(
          device: room.sensors[metric]!.device,
          values: [value],
          lastReading: now,
        ),
    ];
    final changed = Room(
      id: room.id,
      name: room.name,
      devices: room.devices,
      sensors: room.sensors,
      history: room.history,
      limits: [
        (since: now, overrides: {metric: (0, 0, 1800, 2000)}),
      ],
    );
    data.rooms[0] = changed;
    final result = run(
      input: Request(
        TeachingProfile(
          id: 1,
          name: 'Loose',
          startsAt: lesson,
          priorities: request.profile.priorities,
          targets: {...TeachingProfile.defaults, Target.carbon: 9000},
        ),
      ),
    );
    expect(changed.evaluate(metric, 1550), Condition.healthy);
    final decision = result.rooms.first;
    expect(decision.readings[metric]!.value, 1075);
    expect(decision.readings[metric]!.critical, 1550);
    expect(decision.checks[Stage.safety], Verdict.fail);
    expect(decision.score, isNull);
    expect(result.ranked, isNot(contains(decision)));
  });
  test(
    'disk history preserves explanations and account boundaries after restart',
    () async {
      final temp = await Directory.systemTemp.createTemp('recommendations-');
      addTearDown(() => temp.delete(recursive: true));
      final auth = SimulatedAuthentication(iterations: 2, clock: () => now);
      final store = LocalRecommendationStore(directory: () async => temp);
      Future<RecommendationSession> open(String email) async {
        final grant = await auth.signIn(email, demoPassword, remember: true);
        final session = RecommendationSession(grant, store, clock: () => now);
        await session.load();
        return session;
      }

      final viewer = await open(demoEmails[1]);
      final saved = await viewer.generate(request, directory, data);
      viewer.close();
      expect(() => viewer.history, throwsA(AccessFailure.denied));
      directory.entries['room-3'] = const RoomInfo(
        'Different',
        RoomKind.office,
      );
      data.rooms[2].history.clear();
      expect((await open(operatorEmail)).history, isEmpty);
      final history = (await open(demoEmails[1])).history.single;
      expect(history.at, now);
      expect(
        history.request.profile.priorities.choices,
        request.profile.priorities.choices,
      );
      expect(history.rooms[2].name, 'Lab 204');
      expect(history.rooms[2].points, saved.rooms[2].points);
      expect(
        history.rooms[2].readings[Metric.co2]!.value,
        saved.rooms[2].readings[Metric.co2]!.value,
      );
      expect(history.excluded.first.checks, saved.excluded.first.checks);
      expect(history.weights, saved.weights);
      expect(
        history.ranked.map((r) => r.score),
        saved.ranked.map((r) => r.score),
      );
      final file = temp.listSync().single as File;
      await file.writeAsString('{"version":1,"owner":"wrong"}');
      await expectLater(open(demoEmails[1]), throwsFormatException);
    },
  );
  test('revocation cancels a pending history write and prevents access to cached data', () async {
    final auth = SimulatedAuthentication(iterations: 2, clock: () => now);
    final admin = await auth.signIn(
      demoEmails.first,
      demoPassword,
      remember: true,
    );
    final grant = await auth.signIn(
      operatorEmail,
      demoPassword,
      remember: true,
    );
    final store = _Delayed();
    final session = RecommendationSession(grant, store, clock: () => now);
    await session.load();
    final pending = session.generate(request, directory, data);
    await admin.access!.revoke(grant.account.id);
    store.ready.complete();
    await expectLater(pending, throwsA(AccessFailure.denied));
    expect(() => session.history, throwsA(AccessFailure.denied));
    expect(await store.read(grant.account.id), isEmpty);
  });
}
