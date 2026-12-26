import Cocoa
import FlutterMacOS
import UserNotifications

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)

    let center = UNUserNotificationCenter.current()
    center.delegate = self
    center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
      if let error { print("Notification authorization error: \(error.localizedDescription)") }
    }

    let done = UNNotificationAction(identifier: "action_done", title: "Done", options: [])
    let snooze = UNNotificationAction(identifier: "action_snooze_15", title: "Snooze 15m", options: [])
    let skip = UNNotificationAction(identifier: "action_skip", title: "Skip", options: [])
    let category = UNNotificationCategory(
      identifier: "task_reminder",
      actions: [done, snooze, skip],
      intentIdentifiers: [],
      options: []
    )
    center.setNotificationCategories([category])

    // Global hotkey Cmd+Shift+S -> quick capture via mantheonum/capture channel.
    NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard event.modifierFlags.contains([.command, .shift]), event.keyCode == 13 else { return } // 'S'
      guard let controller = (NSApplication.shared.delegate as? FlutterAppDelegate)?.flutterViewController
      else { return }
      let channel = FlutterMethodChannel(
        name: "mantheonum/capture",
        binaryMessenger: controller.engine.binaryMessenger
      )
      channel.invokeMethod("capture", arguments: ["source": "hotkey"])
    }
  }

  // MARK: - UNUserNotificationCenterDelegate (notification action handling)

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    guard let controller = (NSApplication.shared.delegate as? FlutterAppDelegate)?.flutterViewController
    else { return completionHandler() }
    let channel = FlutterMethodChannel(
      name: "mantheonum/capture",
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.invokeMethod(
      "capture",
      arguments: ["source": "notification", "action": response.actionIdentifier]
    )
    completionHandler()
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound, .list])
  }
}
