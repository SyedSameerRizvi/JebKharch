import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/categories_provider.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/shell.dart';

/// App root: onboarding on first launch, then the 4-tab shell.
class JebKharchApp extends ConsumerWidget {
  const JebKharchApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'JebKharch',
    debugShowCheckedModeBanner: false,
    themeMode: ThemeMode.dark,
    // swap for appTheme from lib/theme.dart when feat/theme lands
    darkTheme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.greenAccent,
        brightness: Brightness.dark,
      ),
      useMaterial3: true,
    ),
    home: ref.watch(onboardedProvider).when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      // Settings unreadable: skip onboarding rather than block the app.
      error: (_, _) => const Shell(),
      data: (done) => done ? const Shell() : const OnboardingScreen(),
    ),
  );
}
