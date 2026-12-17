import 'package:material_ui/material_ui.dart';

import 'screens/reminders/reminders_screen.dart';

/// Minimal app root. Theme and bottom nav are owned by Codex / the shell
/// owner; `home` points at Reminders until the 4-tab shell lands.
class JebKharchApp extends StatelessWidget {
  const JebKharchApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JebKharch',
    debugShowCheckedModeBanner: false,
    themeMode: ThemeMode.dark,
    darkTheme: ThemeData(
      brightness: Brightness.dark,
      colorSchemeSeed: Colors.greenAccent,
    ),
    home: const RemindersScreen(),
  );
}
