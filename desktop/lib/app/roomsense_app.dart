import 'package:material_ui/material_ui.dart';

import 'package:roomsense/features/telemetry/domain/environment.dart';
import 'package:roomsense/features/users/application/user_session.dart';
import 'package:roomsense/features/users/infrastructure/simulated_session_repository.dart';
import 'package:roomsense/features/users/presentation/session_scope.dart';

import 'navigation/desktop_shell.dart';
import 'theme.dart';

class RoomSenseApp extends StatefulWidget {
  const RoomSenseApp({
    super.key,
    required this.session,
    this.overviewRepository,
  });

  factory RoomSenseApp.simulated() =>
      RoomSenseApp(session: UserSession(const SimulatedSessionRepository()));

  final UserSession session;
  final TelemetryRepository? overviewRepository;

  @override
  State<RoomSenseApp> createState() => _RoomSenseAppState();
}

class _RoomSenseAppState extends State<RoomSenseApp> {
  ThemeMode _mode = ThemeMode.light;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RoomSense',
    debugShowCheckedModeBanner: false,
    theme: RoomSenseTheme.light,
    darkTheme: RoomSenseTheme.dark,
    themeMode: _mode,
    builder: (context, navigator) =>
        SessionScope(session: widget.session, child: navigator!),
    home: DesktopShell(
      repository: widget.overviewRepository,
      onToggleTheme: () => setState(() {
        _mode = _mode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
      }),
    ),
  );
}
