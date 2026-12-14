import 'package:roomsense/features/users/domain/access.dart';
import 'package:flutter/widgets.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/presentation/telemetry_feed.dart';

import '../application/health_log.dart';
import '../domain/health.dart';

export '../application/assessment.dart';
export '../domain/health.dart';

enum HealthTab {
  overview('Overview'),
  services('Services'),
  performance('Performance'),
  events('Events'),
  diagnostics('Diagnostics');

  const HealthTab(this.label);
  final String label;
}

class HealthController extends ChangeNotifier {
  HealthController(this.feed, HealthSource? source, {this.authorize})
    : log = HealthLog(source) {
    feed.addListener(_received);
    _received();
  }
  final TelemetryFeed feed;
  final HealthLog log;
  final PermissionCheck? authorize;
  final scroll = ScrollController();
  DateTime? _observed;
  HealthTab tab = HealthTab.overview;
  Component component = Component.server;
  Indicator indicator = Indicator.cpu;
  Period period = Period.sixHours;
  Diagnostics? run;
  bool get pending => feed.initialLoading && log.current == null;
  ServiceState state(Component c) =>
      log.current?.state(c) ?? ServiceState.unknown;
  void _received() {
    if (feed.loading) {
      _observed = null;
    } else if ((feed.failed || feed.snapshot != null) &&
        _observed != feed.observedAt) {
      _observed = feed.observedAt;
      log.observe(
        feed.snapshot,
        feed.observedAt,
        failed: feed.failed,
        slow: feed.slow,
      );
    }
    notifyListeners();
  }

  void select(
    HealthTab value, {
    Component? service,
    Indicator? metric,
    Period? window,
  }) {
    if (scroll.hasClients && (value != tab || service != null)) {
      scroll.jumpTo(0);
    }
    tab = value;
    component = service ?? component;
    indicator = metric ?? indicator;
    period = window ?? period;
    notifyListeners();
  }

  void inspect(Component c) => select(HealthTab.services, service: c);
  void diagnose() {
    if (authorize?.call(Permission.health) == false) throw AccessFailure.denied;
    run = log.check(DateTime.now());
    select(HealthTab.diagnostics);
  }

  void showRun(Diagnostics value) {
    run = value;
    if (scroll.hasClients) scroll.jumpTo(0);
    notifyListeners();
  }

  @override
  void dispose() {
    feed.removeListener(_received);
    scroll.dispose();
    super.dispose();
  }
}

class HealthScope extends InheritedNotifier<HealthController> {
  const HealthScope({super.key, required super.notifier, required super.child});
  static HealthController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HealthScope>()!.notifier!;
}
