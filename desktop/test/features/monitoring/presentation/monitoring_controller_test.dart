import 'package:flutter_test/flutter_test.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_controller.dart';
import 'package:roomsense/features/overview/presentation/overview_controller.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

void main() {
  testWidgets(
    'one polling schedule collects during pause and a manual step stays paused',
    (tester) async {
      var now = DateTime(2026, 12, 13, 14);
      final source = SimulatedTelemetryRepository(clock: () => now);
      final overview = OverviewController(source, clock: () => now)..start();
      final live = MonitoringController(
        overview.feed,
        requestRefresh: overview.refresh,
      )..setActive(true);
      await tester.pump();
      expect(live.report!.snapshot, same(overview.report!.snapshot));
      final frozen = live.report;
      live.togglePause();
      for (var i = 0; i < 2; i++) {
        now = now.add(const Duration(seconds: 5));
        await tester.pump(const Duration(seconds: 5));
        expect(overview.report!.snapshot.syncedAt, now);
        expect(live.report, same(frozen));
      }
      live.refresh();
      await tester.pump();
      expect(live.report!.snapshot, same(overview.report!.snapshot));
      expect(live.paused, isTrue);
      now = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(live.report!.snapshot.syncedAt, isNot(now));
      live.togglePause();
      expect(live.report!.snapshot, same(overview.report!.snapshot));
      live.setInterval(const Duration(seconds: 15));
      final previous = live.report;
      now = now.add(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 14));
      expect(live.report, same(previous));
      await tester.pump(const Duration(seconds: 1));
      expect(live.report!.snapshot.syncedAt, now);
      live.setActive(false);
      expect(overview.feed.interval, const Duration(seconds: 30));
      live.dispose();
      overview.dispose();
    },
  );
}
