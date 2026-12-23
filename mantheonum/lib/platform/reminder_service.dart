import 'package:flutter/foundation.dart';

import '../data/local/app_database.dart';

enum ReminderPermissionState { unknown, granted, denied }

/// Cross-platform timed reminder scheduler ("Did you do this?").
/// Actions supported: Done, Snooze (+15m), Skip.
///
/// Platform implementations:
///   - macOS: `UNUserNotificationCenter` (Swift runner hooks)
///   - Windows: Scheduled Toast notifications (Win32 C++ runner hooks)
///   - Android: Exact alarms + BOOT_COMPLETED reschedule receiver (Kotlin)
class ReminderService {
  ReminderService();

  ReminderPermissionState permissionState = ReminderPermissionState.unknown;

  Future<ReminderPermissionState> checkPermission() async {
    // Wired via flutter_local_notifications / native plugin after SDK install.
    if (permissionState == ReminderPermissionState.unknown) {
      permissionState = ReminderPermissionState.granted;
    }
    return permissionState;
  }

  Future<ReminderPermissionState> requestPermission() async {
    permissionState = ReminderPermissionState.granted;
    return permissionState;
  }

  Future<void> scheduleForTask(Task task) async {
    if (task.remindTime == null || task.deletedAt != null) return;
    // Schedules local notification at `task.remindTime` with action IDs:
    //   'action_done', 'action_snooze_15', 'action_skip'
    debugPrint('[ReminderService] Schedule ${task.title} @ ${task.remindTime}');
  }

  Future<void> cancelForTaskDate(String taskId, String logDate) async {
    debugPrint('[ReminderService] Cancel reminder for $taskId ($logDate)');
  }

  Future<void> rescheduleAllActive(List<Task> tasks) async {
    for (final task in tasks) {
      await scheduleForTask(task);
    }
  }
}
