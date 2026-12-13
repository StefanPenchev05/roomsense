import 'package:material_ui/material_ui.dart';

import '../navigation/desktop_shell.dart';
import 'theme.dart';

class RoomSenseApp extends StatefulWidget {
  const RoomSenseApp({super.key});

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
    home: DesktopShell(
      onToggleTheme: () => setState(() {
        _mode = _mode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
      }),
    ),
  );
}
