import 'package:material_ui/material_ui.dart';
import 'package:roomsense/features/settings/presentation/settings_controller.dart';
import 'package:roomsense/features/settings/presentation/settings_scope.dart';
import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/telemetry/infrastructure/simulated_telemetry_repository.dart';
import 'package:roomsense/features/rooms/domain/room_directory.dart';
import 'package:roomsense/features/users/application/profile_service.dart';
import 'package:roomsense/features/users/application/user_session.dart';
import 'package:roomsense/features/users/infrastructure/simulated_account_source.dart';
import 'package:roomsense/features/users/infrastructure/simulated_session_repository.dart';
import 'package:roomsense/features/users/presentation/profile_controller.dart';
import 'package:roomsense/features/users/presentation/profile_page.dart';
import 'package:roomsense/features/users/presentation/session_scope.dart';

import 'navigation/desktop_shell.dart';
import 'theme.dart';

class RoomSenseApp extends StatefulWidget {
  const RoomSenseApp({
    super.key,
    required this.session,
    this.overviewRepository,
    this.settings,
    this.profileStore,
  });

  factory RoomSenseApp.simulated({
    SettingsController? settings,
    ProfileStore? profileStore,
    RoomStore? roomStore,
  }) => RoomSenseApp(
    session: UserSession(const SimulatedSessionRepository()),
    settings: settings,
    profileStore: profileStore,
    overviewRepository: SimulatedTelemetryRepository(roomStore: roomStore),
  );

  final ProfileStore? profileStore;
  final UserSession session;
  final TelemetryRepository? overviewRepository;
  final SettingsController? settings;

  @override
  State<RoomSenseApp> createState() => _RoomSenseAppState();
}

class _RoomSenseAppState extends State<RoomSenseApp> {
  final _local = SettingsController();
  late ProfileController _profile;

  @override
  void initState() {
    super.initState();
    _profile = _startProfile();
  }

  ProfileController _startProfile() => ProfileController(
    ProfileService(
      widget.session,
      const SimulatedAccountSource(),
      widget.profileStore,
    ),
  )..load();

  @override
  void didUpdateWidget(RoomSenseApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.session != oldWidget.session ||
        widget.profileStore != oldWidget.profileStore) {
      _profile.dispose();
      _profile = _startProfile();
    }
  }

  @override
  void dispose() {
    _profile.dispose();
    _local.dispose();
    super.dispose();
  }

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
                child: SessionScope(
                  session: widget.session,
                  child: ProfileScope(notifier: _profile, child: navigator!),
                ),
              ),
            );
          },
          home: Builder(
            builder: (context) => ProfileScope.of(context).signedOut
                ? const SignedOutPage()
                : DesktopShell(
                    repository: widget.overviewRepository,
                    onToggleTheme: () => controller.set(
                      Pref.theme,
                      Theme.of(context).brightness == Brightness.dark
                          ? 'light'
                          : 'dark',
                    ),
                  ),
          ),
        );
      },
    );
  }
}
