import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/settings/domain/display_format.dart';
import 'package:roomsense/features/settings/domain/preferences.dart';
import 'package:roomsense/features/teaching/application/teaching_session.dart';
import 'package:roomsense/features/teaching/domain/priorities.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/teaching/infrastructure/teaching_store.dart';
import 'package:roomsense/features/teaching/presentation/profile_draft.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/users/domain/access.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';

class _DelayedStore extends MemoryTeachingStore {
  final ready = Completer<void>();
  @override
  Future<void> write(
    TeachingBook data, {
    required void Function() checkAccess,
  }) async {
    await ready.future;
    await super.write(data, checkAccess: checkAccess);
  }
}

void main() {
  late Directory dir;
  late SimulatedAuthentication auth;
  late LocalTeachingStore store;
  late DateTime now;
  Future<AuthSession> login(String email) =>
      auth.signIn(email, demoPassword, remember: true);
  TeachingSession session(AuthSession grant) =>
      TeachingSession(grant, store, clock: () => now);
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('teacher-test-');
    now = DateTime.utc(2026, 12, 14, 9);
    auth = SimulatedAuthentication(iterations: 2, clock: () => now);
    store = LocalTeachingStore(directory: () async => dir);
  });
  tearDown(() => dir.delete(recursive: true));

  test(
    'reciprocal comparisons give equal, ordered and conflicting previews',
    () {
      final equal = PriorityPreview(Priorities());
      expect(equal.weights.values, everyElement(.25));
      expect(equal.consistencyRatio, 0);
      final choices = Priorities({
        Comparison.climate: 1,
        Comparison.air: 1,
        Comparison.sound: 1,
      });
      final preview = PriorityPreview(choices);
      expect(preview.weights[Metric.temperature], closeTo(.5, 1e-8));
      expect(preview.weights.values.reduce((a, b) => a + b), closeTo(1, 1e-8));
      expect(preview.consistent, isTrue);
      for (final a in Metric.values) {
        for (final b in Metric.values) {
          expect(choices.ratio(a, b) * choices.ratio(b, a), closeTo(1, 1e-8));
        }
      }
      final cyclic = PriorityPreview(
        Priorities({
          Comparison.climate: 4,
          Comparison.moistureAir: 4,
          Comparison.air: -4,
        }),
      );
      expect(cyclic.consistent, isFalse);
      expect(cyclic.conflict, {
        Metric.temperature,
        Metric.humidity,
        Metric.co2,
      });
      expect(() => Priorities({Comparison.sound: 5}), throwsFormatException);
    },
  );

  test(
    'a restarted account restores every preference and independent selections',
    () async {
      final signed = await login(operatorEmail);
      final first = session(signed);
      final book = await first.load();
      final date = DateTime.utc(2027, 1, 1, 10);
      final profile = TeachingProfile(
        id: 1,
        name: 'Lab',
        description: 'Networks',
        targets: {
          ...TeachingProfile.defaults,
          Target.cool: 19.2,
          Target.carbon: 800,
          Target.duration: 90,
        },
        flexibility: Flexibility.close,
        locations: 'B, Kirchberg',
        requiredFacilities: {Facility.computers},
        preferredFacilities: {Facility.power},
        accessibility: {Accessibility.stepFree},
        startsAt: date,
        setupMinutes: 15,
        requireAvailability: false,
        priorities: Priorities({Comparison.air: -3}),
      );
      final next = book
          .put(profile)
          .put(TeachingProfile(id: 2, name: 'Workshop'));
      await first.save(next);
      first.close();
      final restored = TeachingSession(
        await login(operatorEmail),
        LocalTeachingStore(directory: () async => dir),
        clock: () => now,
      );
      final data = await restored.load();
      expect(data.active!.name, 'Workshop');
      final lab = data.preferred!;
      expect(lab.description, profile.description);
      expect(lab.targets, profile.targets);
      expect(lab.flexibility, Flexibility.close);
      expect(lab.locations, profile.locations);
      expect(lab.requiredFacilities, profile.requiredFacilities);
      expect(lab.preferredFacilities, profile.preferredFacilities);
      expect(lab.accessibility, profile.accessibility);
      expect(lab.requireAvailability, isFalse);
      expect(lab.availableFrom, date.subtract(const Duration(minutes: 15)));
      expect(lab.endsAt, date.add(const Duration(minutes: 90)));
      expect(lab.priorities.choices, profile.priorities.choices);
      final changed = data.select(2, makeDefault: true).select(1);
      await restored.save(changed);
      expect(
        (await store.read(signed.account.id))!.preferred!.name,
        'Workshop',
      );
      final fallback = changed.removeActive();
      expect(fallback.activeId, 2);
      expect(fallback.removeActive().active, isNull);
      expect(fallback.removeActive().valid, isTrue);
    },
  );

  test(
    'operators, viewers and administrators cannot write each other’s profiles',
    () async {
      final grants = [
        await login(operatorEmail),
        await login(demoEmails[1]),
        await login(demoEmails.first),
      ];
      TeachingBook? prior;
      for (final grant in grants) {
        final service = session(grant);
        final book = await service.load();
        expect(book.profiles, isEmpty);
        if (prior != null)
          await expectLater(service.save(prior), throwsA(AccessFailure.denied));
        final next = book.put(TeachingProfile(id: 1, name: grant.account.id));
        await service.save(next);
        prior = next;
      }
      for (final grant in grants) {
        expect((await session(grant).load()).active!.name, grant.account.id);
      }
      expect(grants[1].allows(Permission.thresholds), isFalse);
      expect(grants[1].allows(Permission.manageDevices), isFalse);
      expect(grants[1].allows(Permission.edit), isFalse);
      expect(grants[1].allows(Permission.roles), isFalse);
      expect(dir.listSync(), hasLength(3));
    },
  );

  test('a revoked session cannot finish a pending write or access cached preferences', () async {
    final admin = (await login(demoEmails.first)).access!;
    final grant = await login(demoEmails[1]);
    final slow = _DelayedStore();
    final service = TeachingSession(grant, slow, clock: () => now);
    final data = (await service.load()).put(
      TeachingProfile(id: 1, name: 'Lab'),
    );
    final pending = service.save(data);
    await admin.revoke(grant.account.id);
    slow.ready.complete();
    await expectLater(pending, throwsA(AccessFailure.denied));
    expect(() => service.current, throwsA(AccessFailure.denied));
    expect(await slow.read(data.owner), isNull);
    await expectLater(service.load(), throwsA(AccessFailure.denied));
  });

  test('expired and closed grants fail before reading or writing', () async {
    final grant = await login(operatorEmail);
    final service = session(grant);
    final book = await service.load();
    session(grant).close();
    final old = session(grant)..close();
    await expectLater(old.load(), throwsA(AccessFailure.denied));
    now = grant.expires;
    await expectLater(service.save(book), throwsA(AccessFailure.denied));
    expect(dir.listSync(), isEmpty);
  });

  test('invalid input, corrupt files and mismatched owners never replace saved data', () async {
    final grant = await login(demoEmails[1]);
    final service = session(grant);
    final valid = (await service.load()).put(
      TeachingProfile(id: 1, name: 'Workshop'),
    );
    await service.save(valid);
    final file = dir.listSync().single as File;
    final original = await file.readAsString();
    for (final invalid in [
      TeachingProfile(id: 2, name: ' '),
      TeachingProfile(id: 2, name: 'workshop'),
      TeachingProfile(
        id: 2,
        name: 'Test',
        requiredFacilities: {Facility.board},
        preferredFacilities: {Facility.board},
      ),
      for (final change in [
        {Target.cool: 23},
        {Target.humid: 101},
        {Target.dry: 62},
        {Target.sound: -1},
        {Target.carbon: double.nan},
        {Target.duration: 0},
        {Target.capacity: 15},
        {Target.students: 1.2},
      ])
        TeachingProfile(
          id: 2,
          name: 'Test',
          targets: {...TeachingProfile.defaults, ...change},
        ),
    ]) {
      await expectLater(
        service.save(valid.put(invalid)),
        throwsFormatException,
      );
    }
    await expectLater(service.save(valid.select(42)), throwsFormatException);
    expect(await file.readAsString(), original);
    for (final text in [
      '{',
      jsonEncode({...jsonDecode(original) as Map, 'owner': 'another-user'}),
      jsonEncode({...jsonDecode(original) as Map, 'active': 53}),
    ]) {
      await file.writeAsString(text);
      await expectLater(session(grant).load(), throwsFormatException);
      expect(await file.readAsString(), text);
    }
    await expectLater(store.read('../user'), throwsArgumentError);
  });

  test('French and Fahrenheit drafts preserve precision, validate ranges and reset independently', () {
    final prefs = const Preferences().withValue(Pref.temperature, '°F');
    final display = DisplayFormat(prefs, french: true);
    final base = TeachingProfile(
      id: 1,
      name: 'Lab',
      targets: {...TeachingProfile.defaults, Target.cool: 19.12345},
      locations: 'North',
      priorities: Priorities({Comparison.sound: -2}),
    );
    final draft = ProfileDraft(base, display, id: 1, name: 'Lab');
    expect(draft.build().targets[Target.cool], 19.12345);
    draft.inputs[Target.cool] = '68,9';
    expect(draft.parsed[Target.cool], closeTo(20.5, 1e-9));
    draft.inputs[Target.warm] = '40';
    expect(draft.error(Target.warm), isNotNull);
    draft.resetComfort();
    expect(draft.build().targets[Target.cool], 20);
    expect(draft.choices[Comparison.sound], -2);
    draft.resetAll();
    expect(draft.build().priorities.choices.values, everyElement(0));
    expect(draft.build().locations, isEmpty);
    expect(draft.build().name, 'Lab');
  });
}
