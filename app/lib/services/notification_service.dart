/// Abstract interface for scheduling and canceling local practice reminders.
///
/// Concrete implementations wrap platform-specific notification SDKs (e.g.
/// [FlutterLocalNotificationsService] for Android/iOS).  The interface is
/// kept narrow so the UI and [SettingsService] never depend on a package.
///
/// Architecture position: services layer.
library;

/// Schedules and cancels the daily practice reminder notification.
abstract interface class NotificationService {
  /// Schedules a daily notification at [hour]:[minute] local time.
  ///
  /// Cancels any previously scheduled reminder before creating the new one so
  /// there is never more than one active reminder at a time.
  Future<void> scheduleDailyReminder({required int hour, required int minute});

  /// Cancels any scheduled practice reminder.
  Future<void> cancelReminder();

  /// Returns true when the app has permission to post notifications.
  ///
  /// On Android 13+ the user must grant POST_NOTIFICATIONS; on older versions
  /// the method always returns true.
  Future<bool> hasPermission();

  /// Requests the notification permission from the user.
  ///
  /// Returns true if permission was granted or was already granted.
  Future<bool> requestPermission();
}
