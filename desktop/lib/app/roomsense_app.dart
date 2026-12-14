import 'package:roomsense/features/users/presentation/access_scope.dart';

import 'dart:async';

import 'package:roomsense/features/alerts/domain/alerts.dart';
import 'package:roomsense/features/alerts/infrastructure/alert_store.dart';

import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/teaching/application/teaching_session.dart';
import 'package:roomsense/features/teaching/domain/teaching_profile.dart';
import 'package:roomsense/features/teaching/infrastructure/teaching_store.dart';
import 'package:roomsense/features/teaching/presentation/teaching_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/users/application/profile_service.dart';
import 'package:roomsense/features/users/application/user_session.dart';
import 'package:roomsense/features/users/infrastructure/simulated_account_source.dart';
import 'package:roomsense/features/users/domain/authentication.dart';
import 'package:roomsense/features/users/infrastructure/local_auth_store.dart';
import 'package:roomsense/features/users/infrastructure/simulated_authentication.dart';
import 'package:roomsense/features/users/presentation/auth/access_layout.dart';
import 'package:roomsense/features/users/presentation/auth/access_page.dart';
import 'package:roomsense/features/users/presentation/profile_controller.dart';
import 'package:roomsense/shared/presentation/strings.dart';
import 'package:roomsense/features/users/presentation/session_scope.dart';

import 'package:roomsense/features/recommendations/domain/recommendation.dart';
import 'package:roomsense/features/recommendations/application/recommendation_session.dart';
import 'package:roomsense/features/recommendations/infrastructure/recommendation_store.dart';
import 'package:roomsense/features/recommendations/presentation/recommendation_scope.dart';

import 'navigation/desktop_shell.dart';
import 'navigation/section.dart';
import 'navigation/macos_menu.dart';
import 'theme.dart';

class RoomSenseApp extends StatefulWidget {
  const RoomSenseApp({
    super.key,
    required this.authentication,
    required this.profileStore,
    this.overviewRepository,
    this.alertStore,
    this.teachingStore,
    this.recommendationStore,
    this.slowStart = false,
    this.settings,
    this.clock = DateTime.now,
  });

  factory RoomSenseApp.simulated({
    SettingsController? settings,
    ProfileStore? profileStore,
    LocalAuthStore? authStore,
    RoomStore? roomStore,
    TeachingStore? teachingStore,
    RecommendationStore? recommendationStore,
    AlertStore? alertStore,
    bool slowStart = false,
  }) {
    final auth = SimulatedAuthentication(
      profiles: profileStore,
      store: authStore,
      slowRestore: slowStart,
    );
    return RoomSenseApp(
      authentication: auth,
      alertStore: alertStore,
      teachingStore: teachingStore,
      recommendationStore: recommendationStore,
      slowStart: slowStart,
      settings: settings,
      profileStore: slowStart ? SlowProfileStore(auth.profiles) : auth.profiles,
      overviewRepository: SimulatedTelemetryRepository(roomStore: roomStore)
        ..scenario = slowStart ? Scenario.slow : Scenario.live,
    );
  }

  final TeachingStore? teachingStore;
  final RecommendationStore? recommendationStore;
  final bool slowStart;
  final ProfileStore profileStore;
  final AlertStore? alertStore;
  final AuthenticationRepository authentication;
  final DateTime Function() clock;
  final TelemetryRepository? overviewRepository;
  final SettingsController? settings;

  @override
  State<RoomSenseApp> createState() => _RoomSenseAppState();
}

class _RoomSenseAppState extends State<RoomSenseApp>
    with WidgetsBindingObserver {
  final _local = SettingsController();
  final _alerts = MemoryAlertStore();
  final _teachingStore = MemoryTeachingStore();
  TeachingSession? _teaching;
  final _recommendationStore = MemoryRecommendationStore();
  RecommendationSession? _recommendations;
  SettingsController get _settings => widget.settings ?? _local;
  ProfileController? _profile;
  UserSession? _session;
  AuthSession? _grant;
  Timer? _timer;
  StreamSubscription<String?>? _changes;
  Set<Permission> _rights = const {};

  Future<void> _onAccess(AuthSession grant, String? edited) async {
    if (!mounted || _grant != grant) return;
    final access = grant.access!;
    if (access.invalid != null) {
      _leave(access.invalid!.message);
      return;
    }
    final rights = access.rights;
    if (edited != access.user &&
        rights.length == _rights.length &&
        rights.containsAll(_rights)) {
      return;
    }
    try {
      final account = await access.current();
      if (!mounted || _grant != grant) return;
      // Drop open dialogs and cached views on a permissions change.
      _clear();
      _enter(
        AuthSession(
          account,
          grant.expires,
          grant.passwordChanged,
          access: access,
          started: grant.started,
        ),
      );
    } catch (_) {
      if (mounted && _grant == grant) {
        _leave(AuthFailure.invalidSession.message);
      }
    }
  }

  bool _restoring = true;
  String? _notice;
  String? _destination;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final route = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
    if (route != '/') _destination = route;
    _restore();
  }

  Future<void> _restore() async {
    final source = widget.authentication;
    if (_settings.initializing) {
      await _settings.ready;
      if (!mounted || widget.authentication != source) return;
    }
    AuthSession? grant;
    String? notice;
    try {
      grant = await source.restore();
    } on AuthFailure catch (error) {
      notice = error.message;
    } catch (_) {
      notice = AuthFailure.unavailable.message;
    }
    if (!mounted || widget.authentication != source) return;
    if (grant != null) {
      _enter(grant);
    } else {
      setState(() {
        _restoring = false;
        _notice = notice;
      });
    }
  }

  void _enter(AuthSession grant) {
    if (!mounted) return;
    final remaining = grant.expires.difference(widget.clock());
    if (remaining <= Duration.zero) {
      _leave(AuthFailure.expired.message);
      return;
    }
    _rights = grant.access?.rights ?? const {};
    _changes = grant.access?.changes.listen((id) => _onAccess(grant, id));
    _settings.authorize = grant.allows;
    _settings.selectAccount(grant.account.id);
    final session = UserSession(grant);
    setState(() {
      _navigator = GlobalKey();
      _messenger = GlobalKey();
      _grant = grant;
      _restoring = false;
      _session = session;
      _recommendations = RecommendationSession(
        grant,
        widget.recommendationStore ?? _recommendationStore,
        clock: widget.clock,
      );
      _teaching = TeachingSession(
        grant,
        widget.teachingStore ?? _teachingStore,
        clock: widget.clock,
        slowStart: widget.slowStart,
      );
      _profile =
          ProfileController(
              ProfileService(
                session,
                const SimulatedAccountSource(),
                widget.profileStore,
                authentication: widget.authentication,
                grant: grant,
                clock: widget.clock,
              ),
            )
            ..onSignedOut = () {
              _leave('You signed out.');
            }
            ..load();
      _timer = Timer(remaining, () => _leave(AuthFailure.expired.message));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final grant = _grant;
    if (grant != null && !widget.clock().isBefore(grant.expires)) {
      _leave(AuthFailure.expired.message);
    }
  }

  void _clear() {
    _timer?.cancel();
    _changes?.cancel();
    _changes = null;
    _workspace = GlobalKey<DesktopShellState>();
    _settings.authorize = (_) => false;
    _profile?.dispose();
    _profile = null;
    _recommendations?.close();
    _recommendations = null;
    _teaching?.close();
    _teaching = null;
    _session = null;
    _navigator = GlobalKey();
    _messenger = GlobalKey();
    _grant = null;
    _destination = null;
  }

  void _leave(String message) {
    _settings.selectAccount(null);
    setState(() {
      _clear();
      _notice = message;
      _restoring = false;
    });
  }

  @override
  void didUpdateWidget(RoomSenseApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.authentication != oldWidget.authentication ||
        widget.profileStore != oldWidget.profileStore ||
        widget.teachingStore != oldWidget.teachingStore ||
        widget.recommendationStore != oldWidget.recommendationStore) {
      _clear();
      _restoring = true;
      _restore();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    _local.dispose();
    super.dispose();
  }

  Section? _section(String? path) =>
      Section.values.where((item) => '/${item.name}' == path).firstOrNull;

  Route<void> _route(RouteSettings route) {
    if (_grant == null) {
      return MaterialPageRoute<void>(
        settings: route,
        builder: (context) => _page(context, route.name),
      );
    }
    // A named destination is a section of the existing desktop, never
    // a second workspace with its own menus and telemetry subscriptions.
    final redirect = PageRouteBuilder<void>(
      settings: route,
      opaque: false,
      transitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!redirect.isCurrent) return;
      redirect.navigator!.removeRoute(redirect);
      if (route.name == '/profile') {
        _workspace.currentState?.showProfile();
      } else {
        _workspace.currentState?.selectSection(
          _section(route.name) ?? Section.overview,
        );
      }
    });
    return redirect;
  }

  Widget _page(BuildContext context, String? destination) {
    if (_grant == null) {
      return AccessPage(
        authentication: widget.authentication,
        notice:
            _notice ??
            (destination == null ? null : 'Sign in to open this section.'),
        onSignedIn: (grant) {
          _destination = destination;
          _enter(grant);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _grant != grant) return;
            final context = _messenger.currentContext!;
            _messenger.currentState!.showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                width: (MediaQuery.sizeOf(context).width - 32).clamp(0, 320),
                content: Text(context.tr('Signed in successfully.')),
                duration: const Duration(seconds: 2),
              ),
            );
          });
        },
      );
    }
    final section = _section(destination);
    return DesktopShell(
      key: _workspace,
      account: _grant!.account,
      authorize: _grant!.allows,
      alertStore: widget.alertStore ?? _alerts,
      initialSection: section ?? Section.overview,
      openProfile: destination == '/profile',
      repository: widget.overviewRepository,
      onToggleTheme: () => _settings.set(
        Pref.theme,
        Theme.of(context).brightness == Brightness.dark ? 'light' : 'dark',
      ),
    );
  }

  var _workspace = GlobalKey<DesktopShellState>();
  GlobalKey<NavigatorState> _navigator = GlobalKey();
  GlobalKey<ScaffoldMessengerState> _messenger = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final controller = widget.settings ?? _local;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final prefs = controller.value;
        final language = prefs.get(Pref.language);
        final reduce =
            prefs.get(Pref.reduceMotion) ||
            MediaQuery.disableAnimationsOf(context);
        return MaterialApp(
          // Recreate the entire navigator on a session change. No protected
          // dialog, back entry, shortcut or snackbar survives sign-out.
          navigatorKey: _navigator,
          // The platform route was captured once at startup. Building Flutter's
          // default route stack here would replay it on every account switch.
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/'),
              builder: (context) => _page(context, _destination),
            ),
          ],
          title: 'RoomSense',
          debugShowCheckedModeBanner: false,
          theme: RoomSenseTheme.light,
          darkTheme: RoomSenseTheme.dark,
          themeMode: ThemeMode.values.byName(prefs.get(Pref.theme)),
          themeAnimationDuration: reduce
              ? Duration.zero
              : kThemeAnimationDuration,
          supportedLocales: const [Locale('en'), Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          locale: language == 'system' ? null : Locale(language),
          builder: (context, navigator) {
            final media = MediaQuery.of(context);
            final locale = Localizations.localeOf(context);
            final display = DisplayFormat(
              prefs,
              systemLocale: WidgetsBinding.instance.platformDispatcher.locale
                  .toString(),
              system24: media.alwaysUse24HourFormat,
              french: locale.languageCode == 'fr',
            );
            return MediaQuery(
              data: media.copyWith(
                disableAnimations: reduce,
                alwaysUse24HourFormat: display.use24,
                textScaler: TextScaler.linear(
                  media.textScaler.scale(14) / 14 * prefs.get(Pref.size) / 100,
                ),
              ),
              child: SettingsScope(
                controller: controller,
                display: display,
                child: _restoring
                    ? AccessSkeleton(preferences: controller.initializing)
                    : AccessScope(
                        grant: _grant,
                        child: MacOSMenu(
                          workspace: _session == null ? null : _workspace,
                          child: ScaffoldMessenger(
                            key: _messenger,
                            child: _session == null
                                ? navigator!
                                : SessionScope(
                                    session: _session!,
                                    child: ProfileScope(
                                      notifier: _profile,
                                      child: TeachingScope(
                                        session: _teaching!,
                                        child: RecommendationScope(
                                          session: _recommendations!,
                                          child: navigator!,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
              ),
            );
          },
          onGenerateRoute: _route,
        );
      },
    );
  }
}
