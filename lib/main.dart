import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'db/database.dart';
import 'providers/account_provider.dart';
import 'providers/palette_provider.dart';
import 'providers/reminders_provider.dart' show databaseProvider;
import 'services/cloud.dart';
import 'services/notifications.dart';
import 'theme.dart';
import 'widgets/motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  final palette = await savedPalette(db);
  // Takes over from the splash while notifications and the account start up.
  runApp(_Opening(palette ?? palettes.first));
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
      overrides: [
        cloudProvider.overrideWithValue(cloud),
        databaseProvider.overrideWithValue(db),
        paletteProvider.overrideWith(() => PaletteNotifier(palette)),
      ],
      child: const JebKharchApp(),
    ),
  );
}

class _Opening extends StatelessWidget {
  const _Opening(this.palette);
  final Palette palette;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Theme(
      data: themeFor(palette),
      child: ColoredBox(color: palette.ground, child: const PocketLoader()),
    ),
  );
}
