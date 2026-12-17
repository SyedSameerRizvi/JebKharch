import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NotificationService.instance.init();
  } catch (e) {
    // Reminders still save without notifications; never block app start.
    debugPrint('Notification init failed: $e');
  }
  runApp(const ProviderScope(child: JebKharchApp()));
}
