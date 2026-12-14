import 'package:roomsense/features/users/presentation/access_scope.dart';
import 'package:roomsense/features/system_health/presentation/health_controller.dart';
import 'package:roomsense/features/system_health/infrastructure/simulated_health.dart';
import 'package:roomsense/features/alerts/presentation/alert_scope.dart';
import 'package:roomsense/features/alerts/presentation/alert_controller.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart'
    show demoAdministrator;
import 'package:roomsense/features/users/presentation/profile_controller.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/settings/presentation/settings_services.dart';
import 'package:roomsense/features/monitoring/application/monitoring_report.dart'
    show Window;
import 'package:roomsense/features/analytics/domain/history_range.dart';
import 'package:roomsense/features/analytics/infrastructure/save_history_csv.dart';
import 'package:roomsense/features/analytics/presentation/analytics_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_controller.dart';
import 'package:roomsense/features/monitoring/presentation/monitoring_scope.dart';
import 'package:roomsense/features/overview/presentation/overview_controller.dart';
import 'package:roomsense/features/overview/presentation/overview_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';

import 'package:roomsense/features/users/presentation/profile_page.dart';
import 'package:roomsense/features/settings/presentation/settings_page.dart';

import 'package:roomsense/features/rooms/presentation/room_scope.dart';

import 'section.dart';
import 'section_search.dart';
import 'sidebar.dart';
import 'toolbar.dart';

class DesktopShell extends StatefulWidget {
  const DesktopShell({
    super.key,
    required this.onToggleTheme,
    required this.account,
    required this.authorize,
    required this.alertStore,
    this.repository,
    this.initialSection = Section.overview,
    this.openProfile = false,
  });

  final Account account;
  final PermissionCheck authorize;
  final AlertStore alertStore;
  final TelemetryRepository? repository;

  final VoidCallback onToggleTheme;
  final Section initialSection;
  final bool openProfile;

  @override
  State<DesktopShell> createState() => DesktopShellState();
}

class DesktopShellState extends State<DesktopShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  late Section _current = widget.initialSection;
  String? _roomId;
  bool _collapsed = false;
  late bool _profileOpen = widget.openProfile;
  SettingsGroup _initialGroup = SettingsGroup.appearance;

  late HealthController _health;
  late AlertController _alerts;
  AlertRequest _alertRequest = const AlertRequest();
  late TelemetryRepository _source;
  late OverviewController _overview;
  late AnalyticsController _analytics;
  late MonitoringController _monitoring;

  Preferences? _previous;
  late DisplayFormat _display;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _applyPreferences();
  }

  void _applyPreferences() {
    _display = context.display;
    _analytics.useDisplay(_display);
    final prefs = _display.preferences;
    _alerts.preferences = prefs;
    _alerts.displayName = ProfileScope.of(context).data?.info.fullName;
    final previous = _previous;
    if (prefs == previous) return;
    _previous = prefs;
    bool changed<T extends Object>(Setting<T> key) =>
        previous?.get(key) != prefs.get(key);
    _overview.feed.configure(
      auto: prefs.get(Pref.automatic),
      retry: prefs.get(Pref.reconnect),
      limit: Duration(seconds: prefs.get(Pref.timeout)),
    );
    if (changed(Pref.refresh)) {
      _monitoring.setBackgroundInterval(
        Duration(seconds: prefs.get(Pref.refresh)),
      );
    }
    if (changed(Pref.liveRefresh)) {
      _monitoring.setInterval(Duration(seconds: prefs.get(Pref.liveRefresh)));
    }
    if (changed(Pref.livePeriod)) {
      _monitoring.selectWindow(
        Window.values.firstWhere(
          (w) => w.minutes == prefs.get(Pref.livePeriod),
        ),
      );
    }
    if (changed(Pref.overviewPeriod)) {
      _overview.selectPeriod(
        Period.values.byName(prefs.get(Pref.overviewPeriod)),
      );
    }
    if (changed(Pref.historyPeriod)) {
      _analytics.select(
        range: HistoryRange.rolling(
          Period.values.byName(prefs.get(Pref.historyPeriod)),
        ),
      );
    }
    if (changed(Pref.metric)) {
      final metric = Metric.values.byName(prefs.get(Pref.metric));
      _overview.selectMetric(metric);
      _analytics.select(metric: metric);
    }
    if (changed(Pref.room)) {
      final id = prefs.get(Pref.room);
      final ids = <String>{if (id.isNotEmpty) id};
      _overview.selectRoomId(id.isEmpty ? null : id);
      _monitoring.selectRooms(ids);
      _analytics.select(rooms: ids);
    }
    final source = _source;
    if (source is SimulatedTelemetryRepository && changed(Pref.address)) {
      source.endpoint = Uri.parse(prefs.get(Pref.address));
      if (previous != null) _overview.refresh();
    }
    if (previous == null) _overview.start();
    if (changed(Pref.liveMetric)) {
      final metric = prefs.get(Pref.liveMetric);
      _monitoring.selectMetrics({
        if (metric != 'all') Metric.values.byName(metric),
      });
    }
  }

  bool _can(Permission p) => mounted && widget.authorize(p);

  void _releaseDirectory() {
    final repo = _source;
    if (repo is SimulatedTelemetryRepository &&
        repo.management.authorize == _can) {
      repo.management.authorize = (_) => false;
    }
  }

  void _startTelemetry() {
    _source = widget.repository ?? SimulatedTelemetryRepository();
    final repo = _source;
    if (repo is SimulatedTelemetryRepository) repo.management.authorize = _can;
    _overview = OverviewController(_source);
    _health = HealthController(
      _overview.feed,
      _source is SimulatedTelemetryRepository && _can(Permission.health)
          ? SimulatedHealth()
          : null,
      authorize: _can,
    );
    _alerts = AlertController(
      _overview.feed,
      widget.account,
      widget.alertStore,
      authorize: _can,
      simulatedOwner: _source is SimulatedTelemetryRepository
          ? demoAdministrator
          : null,
      onRecordsChanged: () =>
          _overview.applyAlerts(_alerts.book, widget.account.id),
    );
    _analytics = AnalyticsController(
      _overview.feed,
      authorize: _can,
      refresh: _manualRefresh,
      save: (report) => saveHistoryCsv(report, _display, authorize: _can),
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
      _releaseDirectory();
      _health.dispose();
      _alerts.dispose();
      _analytics.dispose();
      _monitoring.dispose();
      _overview.dispose();
      _startTelemetry();
      _previous = null;
      _applyPreferences();
    }
  }

  void _simulate(Scenario mode) {
    if (!_can(Permission.system)) return;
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
    if (_can(Permission.system) &&
        source is SimulatedTelemetryRepository &&
        source.scenario.interrupted) {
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
    _releaseDirectory();
    _health.dispose();
    _alerts.dispose();
    _analytics.dispose();
    _monitoring.dispose();
    _overview.dispose();
    super.dispose();
  }

  void _open(OverviewDestination target) {
    final rooms = <String>{?_overview.room?.id};
    if (target == OverviewDestination.analytics) {
      _analytics.select(
        metric: _overview.metric,
        rooms: rooms,
        range: HistoryRange.rolling(_overview.period),
      );
    } else if (target == OverviewDestination.monitoring) {
      _monitoring.inspect(rooms);
    }
    _select(switch (target) {
      OverviewDestination.monitoring => Section.monitoring,
      OverviewDestination.analytics => Section.analytics,
      OverviewDestination.rooms => Section.rooms,
      OverviewDestination.devices => Section.devices,
      OverviewDestination.alerts => Section.alerts,
      OverviewDestination.health => Section.health,
    });
  }

  void _openProfile({bool fromAccount = false}) {
    _scaffold.currentState?.closeDrawer();
    _monitoring.setActive(false);
    setState(() {
      _profileOpen = true;
      if (fromAccount) _initialGroup = SettingsGroup.account;
    });
  }

  Widget get _page {
    if (_profileOpen) {
      return ProfilePage(
        onBack: () => _select(_current, group: _initialGroup, roomId: _roomId),
        onTeaching: () => _select(Section.teaching),
        onSettings: (group) => _select(Section.settings, group: group),
      );
    }
    if (!_can(_current.permission)) return const AccessDenied();
    if (_current == Section.settings &&
        _initialGroup != SettingsGroup.appearance) {
      return SettingsPage(initialGroup: _initialGroup);
    }
    return _current.page;
  }

  void _select(
    Section section, {
    String? roomId,
    AlertRequest? alerts,
    SettingsGroup group = SettingsGroup.appearance,
  }) {
    _scaffold.currentState?.closeDrawer();
    _monitoring.setActive(section == Section.monitoring);
    setState(() {
      _profileOpen = false;
      _current = section;
      if (section == Section.alerts) _alertRequest = alerts ?? AlertRequest();
      _roomId = roomId;
      _initialGroup = group;
    });
  }

  void showProfile() {
    if (ModalRoute.isCurrentOf(context) == true) _openProfile();
  }

  void selectSection(Section section) {
    if (ModalRoute.isCurrentOf(context) != true) {
      if (_profileOpen ||
          _current == Section.rooms ||
          _current == Section.teaching ||
          _current == Section.recommendations) {
        Navigator.of(context).maybePop();
        return;
      }
      Navigator.of(context).pop();
    }
    _select(section);
  }

  Future<void> search() async {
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
    final hiddenDirectory =
        source is SimulatedTelemetryRepository &&
        (source.scenario == Scenario.empty ||
            source.scenario == Scenario.noDevices);
    final canResume = hiddenDirectory && _can(Permission.system);
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 600;
    final useDrawer = width < 880;
    final rail = useDrawer || _collapsed;

    Sidebar sidebar({required bool compact}) => Sidebar(
      compact: compact,
      current: _profileOpen ? null : _current,
      onProfile: _openProfile,
      onSelect: _select,
      onSearch: search,
    );

    return AlertScope(
      notifier: _alerts,
      request: _alertRequest,
      open: (request) => _select(Section.alerts, alerts: request),
      room: (id) => _select(Section.rooms, roomId: id),
      health: () {
        _health.select(HealthTab.overview);
        _select(Section.health);
      },
      preferences: () =>
          _select(Section.settings, group: SettingsGroup.notifications),
      refresh: _manualRefresh,
      deviceReadings: (room, device) {
        _monitoring.inspect({room}, device: device);
        _select(Section.monitoring);
      },
      live: (finding) {
        _monitoring.inspect(
          {?finding.roomId},
          device: finding.deviceId,
          sensor: finding.sensor,
          metric: finding.metric,
        );
        _select(Section.monitoring);
      },
      history: (record) {
        final f = record.origin;
        final first = _display.local(f.since);
        final last = _display.local(record.resolved ?? record.last);
        _analytics.select(
          metric: f.metric,
          rooms: {if (f.roomId != null) f.roomId!},
          range: HistoryRange.calendar(
            DateUtils.dateOnly(first),
            DateUtils.dateOnly(last),
          ),
        );
        _select(Section.analytics);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): search,
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): search,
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
                        current: _profileOpen ? null : _current,
                        simulation:
                            _can(Permission.system) &&
                                source is SimulatedTelemetryRepository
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
                        onAlerts: () => _select(
                          Section.alerts,
                          alerts: AlertRequest(tab: AlertTab.inbox),
                        ),
                        onSearch: narrow ? search : null,
                      ),
                      Expanded(
                        child: OverviewScope(
                          controller: _overview,
                          open: _open,
                          refresh: _manualRefresh,
                          child: MonitoringScope(
                            controller: _monitoring,
                            history: (metric, rooms) {
                              _analytics.select(
                                metric: metric,
                                rooms: rooms,
                                range: const HistoryRange.rolling(Period.hour),
                              );
                              _select(Section.analytics);
                            },
                            live: () {
                              final active =
                                  _overview.report?.rooms
                                      .map((r) => r.id)
                                      .toSet() ??
                                  <String>{};
                              final rooms = _analytics.roomIds.intersection(
                                active,
                              );
                              _monitoring.inspect(
                                rooms,
                                metric: _analytics.metric,
                              );
                              _select(Section.monitoring);
                            },
                            child: AnalyticsScope(
                              notifier: _analytics,
                              child: SettingsServices(
                                openTeaching: () => _select(Section.teaching),
                                openProfile: () =>
                                    _openProfile(fromAccount: true),
                                feed: _overview.feed,
                                cachedPlots: () => _analytics.cachedPlots,
                                clearCache: _analytics.clearPlots,
                                resetSimulation:
                                    _can(Permission.system) &&
                                        source is SimulatedTelemetryRepository
                                    ? () {
                                        if (!_can(Permission.system)) return;
                                        setState(source.reset);
                                        _overview.refresh(reset: true);
                                      }
                                    : null,
                                testConnection:
                                    _can(Permission.system) &&
                                        source is SimulatedTelemetryRepository
                                    ? (address, timeout) async {
                                        if (!_can(Permission.system)) {
                                          return AccessFailure.denied.message;
                                        }
                                        final feed = _overview.feed;
                                        final error = await source
                                            .testConnection(address, timeout);
                                        if (error == null &&
                                            mounted &&
                                            feed == _overview.feed) {
                                          feed.recordConnection();
                                        }
                                        return error;
                                      }
                                    : (_, _) async => context.tr(
                                        'Connection test unavailable',
                                      ),
                                child: RoomScope(
                                  service:
                                      source is SimulatedTelemetryRepository &&
                                          (!hiddenDirectory || canResume)
                                      ? source.management
                                      : null,
                                  resumeSimulation: canResume
                                      ? () async {
                                          if (!_can(Permission.system)) return;
                                          setState(
                                            () =>
                                                source.scenario = Scenario.live,
                                          );
                                          await _overview.refresh(reset: true);
                                        }
                                      : null,
                                  selected: _roomId,
                                  open: (id) =>
                                      _select(Section.rooms, roomId: id),
                                  live: (id) {
                                    _monitoring.inspect({id});
                                    _select(Section.monitoring);
                                  },
                                  history: (ids) {
                                    _analytics.select(rooms: ids);
                                    _select(Section.analytics);
                                  },
                                  child: AnimatedSwitcher(
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 180),
                                    child: HealthScope(
                                      notifier: _health,
                                      child: _page,
                                    ),
                                  ),
                                ),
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
