import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/account_provider.dart';
import 'providers/categories_provider.dart';
import 'screens/account/account_screen.dart';
import 'screens/account/recovery_code_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';

/// App root: on a fresh phone login (skippable), then setup, then the 4-tab shell.
class JebKharchApp extends ConsumerWidget {
  const JebKharchApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'JebKharch',
    debugShowCheckedModeBanner: false,
    themeMode: ThemeMode.dark,
    darkTheme: appTheme,
    home: ref
        .watch(onboardedProvider)
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          // Settings unreadable: skip onboarding rather than block the app.
          error: (_, _) => const Shell(),
          data: (done) {
            if (done) return const Shell();
            final code = ref.watch(newRecoveryCodeProvider);
            if (code != null) return RecoveryCodeScreen(code: code);
            final account = ref.watch(accountProvider);
            if (ref.watch(cloudProvider) == null ||
                ref.watch(skipLoginProvider) ||
                account.value != null) {
              return const OnboardingScreen();
            }
            return account.isLoading && !account.hasValue
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
                : const WelcomeScreen();
          },
        ),
  );
}
