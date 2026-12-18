import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'shared/app.dart';
import 'shared/db/database.dart';
import 'shared/providers/account_provider.dart';
import 'shared/providers/bot_provider.dart';
import 'shared/providers/palette_provider.dart';
import 'shared/providers/reminders_provider.dart' show databaseProvider;
import 'shared/services/bot_service.dart';
import 'shared/services/cloud.dart';
import 'shared/theme.dart';
import 'web_notifications.dart';

/// The browser version of ../lib/main.dart. web/index.html shows the loading
/// pocket until the first frame.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  databaseFactory = databaseFactoryFfiWeb; // SQLite, kept in this browser
  final db = AppDatabase();
  final palette = await savedPalette(db);
  Cloud? cloud;
  try {
    cloud = await Cloud.connect();
  } catch (e) {
    debugPrint('Cloud init failed: ${e.runtimeType}');
  }
  try {
    NotificationService.instance.start(await db.reminders());
  } catch (e) {
    debugPrint('Alerts failed to start: ${e.runtimeType}');
  }
  runApp(
    ProviderScope(
      overrides: [
        cloudProvider.overrideWithValue(cloud),
        databaseProvider.overrideWithValue(db),
        paletteProvider.overrideWith(
          () => PaletteNotifier(palette ?? palettes.first),
        ),
        // Same site: server.js adds the app token, so it is not in this code.
        botServiceProvider.overrideWithValue(
          BotService(url: Uri.base.origin, token: ''),
        ),
      ],
      child: const JebKharchApp(),
    ),
  );
}
