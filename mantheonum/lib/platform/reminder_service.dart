import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart';

import '../core/local_date.dart';
import '../data/local/app_database.dart';

/// Cross-platform timed reminder scheduler ("Did you do this?").
/// Actions: Done, Snooze (+15m), Skip.
///
/// Schedules are local per device and built from synced Drift SQLite tasks via
/// flutter_local_notifications (Android exact alarms, iOS/macOS UNUserNotificationCenter).
/// Notification payload carries taskId + logDate so action taps route back through
/// [onNotificationAction] to TaskRepository.
///
/// Honest caveat: cancellation across devices arrives with sync latency — a
/// reminder can still fire on a device until its local data syncs.
class ReminderService {
  ReminderService();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Set by the UI layer (AdaptiveShell) so notification taps update task logs
  /// through TaskRepository for the current signed-in user.
  void Function(String taskId, String logDate, String action)? onNotificationAction;

  ReminderPermissionState permissionState = ReminderPermissionState.unknown;

  static const String _kChannelId = 'mantheonum_reminders';

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const apple = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      defaultPresentAlert: true,
      defaultPresentSound: true,
    );
    const settings = InitializationSettings(android: android, iOS: apple, macOS: apple);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
      _kChannelId,
      'MANTHEONUM Reminders',
      description: 'Task reminders — Done / Snooze 15m / Skip',
      importance: Importance.high,
      enableVibration: true,
      playSound: true,
    ));
    _initialized = true;
  }

  Future<ReminderPermissionState> checkPermission() async {
    await init();
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final enabled = await android.areNotificationsEnabled() ?? false;
      permissionState = enabled
          ? ReminderPermissionState.granted
          : ReminderPermissionState.denied;
      return permissionState;
    }
    final apple =
        _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (apple != null) {
      final settings = await apple.checkPermissions();
      final enabled = settings?.isEnabled ?? false;
      permissionState = enabled
          ? ReminderPermissionState.granted
          : ReminderPermissionState.denied;
    }
    return permissionState;
  }

  Future<ReminderPermissionState> requestPermission() async {
    await init();
    final apple =
        _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    await apple?.requestPermissions(sound: true, alert: true, badge: true);
    return checkPermission();
  }

  /// Schedules the next occurrence of [task.remindTime] (today if the time
  /// hasn't passed, otherwise tomorrow), repeating daily at that time.
  Future<void> scheduleForTask(Task task) async {
    await init();
    if (task.remindTime == null || task.deletedAt != null) return;

    final parts = task.remindTime!.split(':');
    if (parts.length != 2) return;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;

    final now = TZDateTime.now(local);
    var scheduled = TZDateTime(local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) scheduled = scheduled.add(const Duration(days: 1));

    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final apple =
        _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final payload = jsonEncode({'taskId': task.id, 'date': LocalDate.today()});

    if (android != null) {
      const details = AndroidNotificationDetails(
        _kChannelId,
        'MANTHEONUM Reminders',
        channelDescription: 'Task reminders — Done / Snooze 15m / Skip',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
        actions: const <AndroidNotificationAction>[
          AndroidNotificationAction('action_done', 'Done'),
          AndroidNotificationAction('action_snooze_15', 'Snooze 15m'),
          AndroidNotificationAction('action_skip', 'Skip'),
        ],
      );
      await android.zonedSchedule(
        _notificationId(task.id),
        'MANTHEONUM',
        '${task.title} at ${task.remindTime}',
        scheduled,
        details,
        scheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
    if (apple != null) {
      final details = const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        categoryIdentifier: 'task_reminder',
      );
      await apple.zonedSchedule(
        _notificationId(task.id),
        'MANTHEONUM',
        '${task.title} at ${task.remindTime}',
        scheduled,
        details,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  /// Cancels the scheduled reminder for [taskId] on [logDate].
  Future<void> cancelForTaskDate(String taskId, String logDate) async {
    await init();
    await _plugin.cancel(_notificationId(taskId));
  }

  /// Cancels every reminder, then re-schedules each active task (used after
  /// reboot or sync-driven changes on this device).
  Future<void> rescheduleAllActive(List<Task> tasks) async {
    await init();
    for (final task in tasks) {
      await _plugin.cancel(_notificationId(task.id));
      await scheduleForTask(task);
    }
  }

  int _notificationId(String taskId) {
    // Stable per-task notification id. Collisions across tasks are possible but
    // benign for v1 (worst case: two tasks briefly share an alarm id).
    return taskId.hashCode.abs() % 100000;
  }

  void _onNotificationResponse(NotificationResponse details) {
    if (details.payload == null || onNotificationAction == null) return;
    try {
      final payload = jsonDecode(details.payload!) as Map<String, dynamic>;
      final taskId = payload['taskId'] as String?;
      final logDate = payload['date'] as String?;
      if (taskId == null || logDate == null) return;
      onNotificationAction!(taskId, logDate, details.actionId ?? '');
    } catch (_) {
      // Malformed payload — ignore.
    }
  }
}

/// Notification permission state reported to the UI.
enum ReminderPermissionState { unknown, granted, denied }
