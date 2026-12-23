# Native Platform Bridges

This folder documents the thin native runner hooks paired with Dart services in `lib/platform/`.

## Windows (C++ Runner)
- **Global Hotkey (`Ctrl+Shift+S`)**: Register via Win32 `RegisterHotKey` or `hotkey_manager` plugin; invoke MethodChannel `mantheonum/capture`.
- **System Tray & Start-at-Login**: `tray_manager` + optional HKCU Run registry toggle.
- **Scheduled Toast Notifications**: Windows App SDK / `ToastNotificationManager` with action buttons (`Done`, `Snooze +15m`, `Skip`).

## macOS (Swift Runner)
- **Menu Bar Item & Global Hotkey (`Cmd+Shift+S`)**: `NSStatusBar` + Carbon/hotKey listener invoking `mantheonum/capture`.
- **Notifications**: `UNUserNotificationCenter` with category actions (`action_done`, `action_snooze_15`, `action_skip`).

## Android (Kotlin)
- **Share Sheet Target (`<= 2` taps)**: Add `<intent-filter>` for `android.intent.action.SEND` (`text/plain`, `*/*`) in `android/app/src/main/AndroidManifest.xml` forwarding shared payload over `mantheonum/capture`.
- **Exact Alarms & Reboot Rescheduling**: Request `POST_NOTIFICATIONS` + `SCHEDULE_EXACT_ALARM`, add `RECEIVE_BOOT_COMPLETED` receiver to call `ReminderService.rescheduleAllActive`.
- **Battery Optimization Guidance**: Show Settings hint with deep-link to app battery settings on OEM phones.
