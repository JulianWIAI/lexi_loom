/// Flutter Local Notifications implementation of [NotificationService].
///
/// Schedules a single daily practice reminder using [flutter_local_notifications].
/// On Android 13+ (API 33) the POST_NOTIFICATIONS permission is required.
///
/// The reminder fires every day at the user-configured hour and minute in the
/// device's local timezone, implemented via [zonedSchedule] with
/// [DateTimeComponents.time] so it repeats at the same wall-clock time
/// regardless of DST transitions.  Notification id 1 is reserved for the
/// practice reminder so the slot is always reused when the schedule changes.
///
/// Architecture position: services layer — injected via [notificationServiceProvider].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'notification_service.dart';

/// ID reserved for the daily practice reminder notification.
const int _kReminderId = 1;

/// Channel id used on Android for the practice reminder.
const String _kChannelId = 'practice_reminder';

/// Concrete [NotificationService] backed by [flutter_local_notifications].
class FlutterLocalNotificationsService implements NotificationService {
  FlutterLocalNotificationsService()
    : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Whether [initialize] has already been called.
  bool _initialized = false;

  /// Initializes the plugin and timezone data once; safe to call multiple times.
  Future<void> initialize() async {
    if (_initialized) return;
    // Initialize the tz database so zonedSchedule can resolve local time.
    tz_data.initializeTimeZones();
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings darwinSettings =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        );
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await _plugin.initialize(settings);
    _initialized = true;
  }

  @override
  Future<bool> hasPermission() async {
    await initialize();
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final bool? granted = await android.areNotificationsEnabled();
      return granted ?? false;
    }
    final IOSFlutterLocalNotificationsPlugin? ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios == null) return true;
    final NotificationsEnabledOptions? permissions = await ios
        .checkPermissions();
    return permissions?.isEnabled ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final bool? granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }
    final IOSFlutterLocalNotificationsPlugin? ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios == null) return true;
    final bool? granted = await ios.requestPermissions(
      alert: true,
      sound: true,
    );
    return granted ?? false;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    await initialize();
    // Cancel any existing reminder before rescheduling.
    await _plugin.cancel(_kReminderId);

    // Build the next occurrence of [hour]:[minute] in the local timezone.
    final tz.TZDateTime scheduledDate = _nextInstanceOfTime(hour, minute);

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          _kChannelId,
          'Practice reminders',
          channelDescription: 'Daily reminder to practice your vocabulary.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        );
    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    // DateTimeComponents.time makes the trigger repeat at the same wall-clock
    // time each day regardless of DST transitions.
    // inexactAllowWhileIdle avoids the SCHEDULE_EXACT_ALARM permission (required
    // since Android 12) while still waking the device; the system may delay
    // delivery by a few minutes during Doze — acceptable for a daily reminder.
    // uiLocalNotificationDateInterpretation is a required iOS legacy parameter;
    // absoluteTime is correct for a fixed time-of-day trigger.
    await _plugin.zonedSchedule(
      _kReminderId,
      'A little language time?',
      'A short study session is here whenever it fits.',
      scheduledDate,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancelReminder() async {
    await initialize();
    await _plugin.cancel(_kReminderId);
    debugPrint('[NotificationService] Practice reminder canceled.');
  }

  /// Returns the next [tz.TZDateTime] at [hour]:[minute] in the local timezone.
  ///
  /// If the time has already passed today, returns the same time tomorrow.
  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
