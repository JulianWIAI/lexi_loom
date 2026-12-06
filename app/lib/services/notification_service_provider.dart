/// Riverpod provider for [NotificationService].
///
/// Exposes a [FlutterLocalNotificationsService] singleton.  Widgets and
/// providers that need to schedule or cancel reminders read this provider
/// rather than constructing the service directly, keeping them testable.
///
/// Architecture position: services layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'flutter_local_notifications_service.dart';
import 'notification_service.dart';

/// Provider that returns the app-wide [NotificationService] instance.
final notificationServiceProvider = Provider<NotificationService>(
  (_) => FlutterLocalNotificationsService(),
);
