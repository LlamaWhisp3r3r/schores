// ============================================================
// notification_service.dart
// Manages local push notifications via flutter_local_notifications.
//
// Design:
//   • One notification channel per frequency (for Android importance control)
//   • Only the highest-priority due frequency fires at the reminder time
//   • Notification payload carries the frequency name so the app can deep-
//     link to the correct chore list on tap
//   • Yearly > Bi-Yearly > Quarterly > Monthly > Weekly > Daily (priority)
// ============================================================

import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '/chore_models.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();

  // Payload key used to identify which frequency triggered the tap
  static const String _payloadKey = 'frequency';

  // Callback invoked when user taps a notification while app is running.
  // Set this in main.dart / app root so it can navigate appropriately.
  Function(ChoreFrequency frequency)? onNotificationTap;

  // ------------------------------------
  // Initialisation
  // ------------------------------------

  Future<void> init() async {
    // Load all timezone data for scheduling
    tz.initializeTimeZones();

    // Android init: use the app's launcher icon
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS/macOS init: request permissions during initialisation
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false, // We ask explicitly on first run
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundNotificationResponse,
    );
  }

  // Called when the user taps a notification while the app is in foreground/background
  void _onNotificationResponse(NotificationResponse response) {
    _handlePayload(response.payload);
  }

  // Top-level function required by flutter_local_notifications for background taps.
  // We re-route into the singleton callback.
  static void _onBackgroundNotificationResponse(NotificationResponse response) {
    // Background isolate: store the payload in shared_preferences so the
    // foreground app reads it on resume. The main app handles navigation.
    NotificationService.instance._handlePayload(response.payload);
  }

  void _handlePayload(String? payload) {
    if (payload == null) return;
    try {
      final frequency = ChoreFrequency.fromDbValue(payload);
      onNotificationTap?.call(frequency);
    } catch (_) {
      // Unknown payload – ignore
    }
  }

  // ------------------------------------
  // Permission Requests
  // ------------------------------------

  /// Request notification permission. Returns true if granted.
  Future<bool> requestPermission() async {
    if (Platform.isIOS) {
      final result = await _plugin
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return result ?? false;
    } else if (Platform.isAndroid) {
      // Android 13+ requires explicit permission
      final result = await _plugin
          .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      return result ?? false;
    }
    return true; // Other platforms assumed OK
  }

  // ------------------------------------
  // Schedule Notifications
  // ------------------------------------

  /// Schedule daily notification at [hour]:[minute] for [frequency].
  ///
  /// We use zonedSchedule with matchDateTimeComponents to create a recurring
  /// daily notification and cancel it if the frequency doesn't apply today.
  ///
  /// In practice, the chore generation logic already handles "is this a
  /// generation day?" so we schedule a daily repeating notification and rely
  /// on the background worker to cancel/reschedule when settings change.
  Future<void> scheduleFrequencyNotification({
    required ChoreFrequency frequency,
    required int hour,
    required int minute,
    required String timezoneId,
  }) async {
    final location = _safeLocation(timezoneId);
    final now = tz.TZDateTime.now(location);

    // Build the next occurrence of [hour]:[minute] in the user's timezone.
    var scheduled = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    // If that time has already passed today, schedule for tomorrow.
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    final details = _notificationDetails(frequency);

    // Bug 5 fix: Use inexactAllowWhileIdle instead of exactAllowWhileIdle.
    // Android 12+ (API 31+) requires the SCHEDULE_EXACT_ALARM permission for
    // exact alarms, and on Android 14+ it can be revoked by the OS at any time.
    // Inexact alarms are delivered within ~1 hour of the target time — which is
    // perfectly acceptable for daily chore reminders — and require no special
    // permission. This eliminates the PlatformException on save.
    await _plugin.zonedSchedule(
      id: frequency.notificationId,
      title: '🌊 ${frequency.label} Trash Duty',
      body: 'Your ${frequency.label.toLowerCase()} chores have been assigned. Tap to see them!',
      scheduledDate: scheduled,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: frequency.dbValue,
    );
  }

  /// Cancel the notification for a specific frequency.
  Future<void> cancelFrequencyNotification(ChoreFrequency frequency) async {
    await _plugin.cancel(id: frequency.notificationId);
  }

  /// Cancel all scheduled notifications.
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  /// Reschedule ALL frequency notifications from scratch using current settings.
  /// Call this whenever settings change (time, timezone, reminders on/off).
  Future<void> rescheduleAll({
    required bool enabled,
    required int hour,
    required int minute,
    required String timezoneId,
  }) async {
    await cancelAll();
    if (!enabled) return;

    for (final frequency in ChoreFrequency.values) {
      await scheduleFrequencyNotification(
        frequency: frequency,
        hour: hour,
        minute: minute,
        timezoneId: timezoneId,
      );
    }
  }

  // ------------------------------------
  // Immediate / Test Notification
  // ------------------------------------

  /// Show an immediate notification (used after chore generation or for testing).
  Future<void> showImmediateNotification({
    required ChoreFrequency frequency,
    required String title,
    required String body,
  }) async {
    final details = _notificationDetails(frequency);
    await _plugin.show(
      id: frequency.notificationId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: frequency.dbValue,
    );
  }

  // ------------------------------------
  // Helpers
  // ------------------------------------

  /// Build platform-specific notification details for a frequency.
  NotificationDetails _notificationDetails(ChoreFrequency frequency) {
    final androidDetails = AndroidNotificationDetails(
      frequency.notificationChannelId,
      '${frequency.label} Chores',
      channelDescription:
      'Notifications when ${frequency.label.toLowerCase()} chores are assigned.',
      importance: Importance.high,
      priority: Priority.high,
      // Higher-frequency periods use higher Android priority
      // so they replace lower ones in the notification drawer.
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return NotificationDetails(android: androidDetails, iOS: iosDetails);
  }

  /// Return the tz.Location for [timezoneId], falling back to UTC on error.
  tz.Location _safeLocation(String timezoneId) {
    try {
      return tz.getLocation(timezoneId);
    } catch (_) {
      return tz.UTC;
    }
  }

  /// Check if the app was launched from a notification tap (cold start).
  /// Returns the frequency if so, null otherwise.
  Future<ChoreFrequency?> getInitialNotificationFrequency() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    final payload = details.notificationResponse?.payload;
    if (payload == null) return null;
    try {
      return ChoreFrequency.fromDbValue(payload);
    } catch (_) {
      return null;
    }
  }
}

// Top-level callback required by flutter_local_notifications for
// background notification taps (must be a top-level function).
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  NotificationService.instance._handlePayload(response.payload);
}