import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'providers/account_provider.dart';
import 'services/cloud.dart';
import 'services/notifications.dart';
import 'theme.dart';
import 'widgets/motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Takes over from the splash while notifications and the account start up.
  runApp(const _Opening());
  try {
    await NotificationService.instance.init();
  } catch (e) {
    // Reminders still save without notifications; never block app start.
    debugPrint('Notification init failed: $e');
  }
  Cloud? cloud;
  try {
    cloud = await Cloud.connect();
  } catch (e) {
    // The app works without an account; never block app start.
    debugPrint('Cloud init failed: ${e.runtimeType}');
  }
  runApp(
    ProviderScope(
      overrides: [cloudProvider.overrideWithValue(cloud)],
      child: const JebKharchApp(),
    ),
  );
}

class _Opening extends StatelessWidget {
  const _Opening();
  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(color: PocketColors.ground, child: PocketLoader()),
  );
}
