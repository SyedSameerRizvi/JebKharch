import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';

/// Fully local reminder notifications (AGENTS.md 3.9 / 7.2): fixed text, no
/// network, no LLM. Notification id = reminder id.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _askedPermissions = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription: 'Deadline reminders you set in Jugaar',
      importance: Importance.max,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
  }

  /// Asked the first time the user saves a reminder (7.2), once per app run.
  Future<void> _ensurePermissions() async {
    if (_askedPermissions) return;
    _askedPermissions = true;
    await _android?.requestNotificationsPermission();
    if (await _android?.canScheduleExactNotifications() == false) {
      // Opens system settings; needed so the 1-minute demo fires on time.
      await _android?.requestExactAlarmsPermission();
    }
  }

  // shortcut: no re-sync on app start (boot receiver covers reboots); add one if notifications go missing after app updates.
  /// Cancels any old notification for [r], then schedules a new one if its
  /// trigger time is still ahead. Call on every save, edit and done toggle.
  Future<void> sync(Reminder r) async {
    final id = r.id!;
    await _plugin.cancel(id: id);
    if (triggerTime(r, DateTime.now()) == null) return;
    await _ensurePermissions();
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    // Only now: the permission screens can take minutes, and scheduling a time
    // that has passed throws.
    final at = triggerTime(r, DateTime.now());
    if (at == null) return;
    await _plugin.zonedSchedule(
      id: id,
      title: '⏰ ${r.title}',
      body: 'Due ${formatDue(r.dueAt)}. Lock in 🔒',
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: _details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
