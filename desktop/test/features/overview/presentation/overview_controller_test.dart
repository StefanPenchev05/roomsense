import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/overview/domain/environment.dart';
import 'package:roomsense/features/overview/infrastructure/simulated_overview_repository.dart';
import 'package:roomsense/features/overview/presentation/overview_controller.dart';

class _Requests implements OverviewRepository {
  final pending = <Completer<Snapshot>>[];
  @override
  Future<Snapshot> fetch() {
    final request = Completer<Snapshot>();
    pending.add(request);
    return request.future;
  }
}

void main() {
  testWidgets(
    'automatic sync updates filters, measurements and incidents in place',
    (tester) async {
      var now = DateTime(2026, 12, 13, 14);
      final source = SimulatedOverviewRepository(clock: () => now);
      final model = OverviewController(source, clock: () => now)..start();
      await tester.pump();
      model.selectRoom(model.report!.rooms[3]);
      model.selectMetric(Metric.noise);
      model.selectPeriod(Period.day);
      final first = model.report!;
      expect(first.alertsFor(model.room), hasLength(1));
      now = now.add(const Duration(minutes: 4));
      await tester.pump(const Duration(seconds: 29));
      expect(model.report, same(first));
      await tester.pump(const Duration(seconds: 1));
      expect(model.report!.snapshot.syncedAt, now);
      expect(model.room!.name, 'Studio');
      expect(model.metric, Metric.noise);
      expect(model.period, Period.day);
      expect(model.report!.alertsFor(model.room), isEmpty);
      expect(model.report!.connected, 12);
      expect(model.room!.availability(model.metric, now), Availability.current);
      source.scenario = Scenario.empty;
      await tester.pump(const Duration(seconds: 30));
      expect(model.room, isNull);
      model.dispose();
    },
  );

  testWidgets(
    'overlapping requests cannot replace newer data or notify after disposal',
    (tester) async {
      final source = _Requests();
      final model = OverviewController(source)..start();
      await tester.pump(const Duration(seconds: 30));
      expect(source.pending, hasLength(1));
      final newer = model.refresh(reset: true);
      final data = await SimulatedOverviewRepository().fetch();
      source.pending.last.complete(data);
      await newer;
      source.pending.first.completeError(StateError('superseded'));
      await tester.pump();
      expect(model.report!.snapshot, same(data));
      expect(model.failed, isFalse);
      expect(model.loading, isFalse);
      model.refresh();
      source.pending.last.completeError(StateError('connection failed'));
      await tester.pump();
      expect(model.report!.snapshot, same(data));
      expect(model.failed, isTrue);
      model.refresh();
      model.dispose();
      source.pending.last.complete(data);
      await tester.pump(const Duration(minutes: 1));
      expect(source.pending, hasLength(4));
      expect(tester.takeException(), isNull);
    },
  );
}
