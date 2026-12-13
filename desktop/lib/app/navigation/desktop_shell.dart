import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/analytics/infrastructure/save_history_csv.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/overview/presentation/overview_controller.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

import 'macos_menu.dart';
import 'section.dart';
import 'section_search.dart';
import 'sidebar.dart';
import 'toolbar.dart';

class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key, required this.onToggleTheme, this.repository});

  final TelemetryRepository? repository;

  final VoidCallback onToggleTheme;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  Section _current = Section.overview;
  bool _collapsed = false;

  late TelemetryRepository _source;
  late OverviewController _overview;
  late AnalyticsController _analytics;
  late MonitoringController _monitoring;

  void _startTelemetry() {
    _source = widget.repository ?? SimulatedTelemetryRepository();
    _overview = OverviewController(_source)..start();
    _analytics = AnalyticsController(
      _overview.feed,
      refresh: _manualRefresh,
      save: saveHistoryCsv,
    );
    _monitoring = MonitoringController(
      _overview.feed,
      requestRefresh: _manualRefresh,
    )..setActive(_current == Section.monitoring);
  }

  @override
  void didUpdateWidget(DesktopShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      _analytics.dispose();
      _monitoring.dispose();
      _overview.dispose();
      _startTelemetry();
    }
  }

  void _simulate(Scenario mode) {
    final source = _source;
    if (source is! SimulatedTelemetryRepository) return;
    setState(() {
      source.scenario = mode;
      _overview.refresh(reset: true);
      // Fail a single request so Retry and the next automatic sync can recover.
      if (mode == Scenario.failure) source.scenario = Scenario.live;
    });
  }

  void _manualRefresh() {
    final source = _source;
    if (source is SimulatedTelemetryRepository &&
        (source.scenario == Scenario.offline ||
            source.scenario == Scenario.backend)) {
      // Manual retries restore the simulated link. Polls keep the outage active.
      setState(() => source.scenario = Scenario.live);
    }
    _overview.refresh();
  }

  @override
  void initState() {
    super.initState();
    _startTelemetry();
  }

  @override
  void dispose() {
    _analytics.dispose();
    _monitoring.dispose();
    _overview.dispose();
    super.dispose();
  }

  void _open(OverviewDestination target) => _select(switch (target) {
    OverviewDestination.monitoring => Section.monitoring,
    OverviewDestination.analytics => Section.analytics,
    OverviewDestination.rooms => Section.rooms,
    OverviewDestination.devices => Section.devices,
    OverviewDestination.alerts => Section.alerts,
    OverviewDestination.health => Section.health,
  });

  void _select(Section section) {
    _scaffold.currentState?.closeDrawer();
    _monitoring.setActive(section == Section.monitoring);
    setState(() => _current = section);
  }

  Future<void> _search() async {
    if (ModalRoute.isCurrentOf(context) != true) return;
    _scaffold.currentState?.closeDrawer();
    final selected = await showDialog<Section>(
      context: context,
      builder: (_) => const SectionSearch(),
    );
    if (mounted && selected != null) _select(selected);
  }

  @override
  Widget build(BuildContext context) {
    final source = _source;
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 600;
    final useDrawer = width < 880;
    final rail = useDrawer || _collapsed;

    Sidebar sidebar({required bool compact}) => Sidebar(
      compact: compact,
      current: _current,
      onSelect: _select,
      onSearch: _search,
    );

    return MacOSMenu(
      onSearch: _search,
      onSelect: (section) {
        if (ModalRoute.isCurrentOf(context) != true) {
          Navigator.of(context).pop();
        }
        _select(section);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _search,
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _search,
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            key: _scaffold,
            drawer: useDrawer
                ? Drawer(
                    width: Sidebar.width,
                    shape: const RoundedRectangleBorder(),
                    child: sidebar(compact: false),
                  )
                : null,
            body: Row(
              children: [
                if (!narrow) sidebar(compact: rail),
                Expanded(
                  child: Column(
                    children: [
                      WorkspaceToolbar(
                        current: _current,
                        simulation: source is SimulatedTelemetryRepository
                            ? source.scenario
                            : null,
                        onScenarioChanged: _simulate,
                        collapsed: rail,
                        onMenu: () {
                          if (useDrawer) {
                            _scaffold.currentState!.openDrawer();
                          } else {
                            setState(() => _collapsed = !_collapsed);
                          }
                        },
                        onToggleTheme: widget.onToggleTheme,
                        onAlerts: () => _select(Section.alerts),
                        onSearch: narrow ? _search : null,
                      ),
                      Expanded(
                        child: OverviewScope(
                          controller: _overview,
                          open: _open,
                          refresh: _manualRefresh,
                          child: MonitoringScope(
                            controller: _monitoring,
                            child: AnalyticsScope(
                              notifier: _analytics,
                              child: AnimatedSwitcher(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                child: _current.page,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
