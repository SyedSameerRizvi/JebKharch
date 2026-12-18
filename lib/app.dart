import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/account_provider.dart';
import 'providers/categories_provider.dart';
import 'providers/palette_provider.dart';
import 'screens/account/recovery_code_screen.dart';
import 'screens/account/welcome_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';
import 'widgets/motion.dart';

const _loading = Scaffold(body: PocketLoader());

/// App root: on a fresh phone login (skippable), then setup, then the 4-tab shell.
class JebKharchApp extends ConsumerWidget {
  const JebKharchApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'Jugaar',
    debugShowCheckedModeBanner: false,
    theme: themeFor(ref.watch(paletteProvider)),
    themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 450),
    home: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      // The welcome pocket takes over from the loading one, so
      // neither of them fades.
      transitionBuilder: (child, a) =>
          child is WelcomeScreen || child == _loading
          ? child
          : FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: a.drive(Tween(begin: .95, end: 1)),
                child: child,
              ),
            ),
      child: ref
          .watch(onboardedProvider)
          .when(
            loading: () => _loading,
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
                  ? _loading
                  : const WelcomeScreen();
            },
          ),
    ),
  );
}
