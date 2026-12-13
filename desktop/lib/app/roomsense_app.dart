import 'package:material_ui/material_ui.dart';

import '../navigation/desktop_shell.dart';
import 'session.dart';
import 'theme.dart';

class RoomSenseApp extends StatefulWidget {
  const RoomSenseApp({super.key, this.user = demoUser});

  final UserProfile user;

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
        Session(user: widget.user, child: navigator!),
    home: DesktopShell(
      onToggleTheme: () => setState(() {
        _mode = _mode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
      }),
    ),
  );
}
