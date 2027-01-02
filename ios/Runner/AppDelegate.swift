import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Kosta Daily push straight through APNs (no Firebase). Dart side:
  // lib/features/kosta_daily/presentation/chat_push_messaging.dart
  private var apnsChannel: FlutterMethodChannel?
  private var timerActivityChannel: TimerActivityChannel?
  private var apnsToken: String?
  private var tokenWaiters: [FlutterResult] = []
  private var pendingRoomId: Int?
  private var dartReady = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "kosta_daily/apns",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleApns(call, result: result)
    }
    apnsChannel = channel
    timerActivityChannel = TimerActivityChannel(
      messenger: engineBridge.applicationRegistrar.messenger())
  }

  private func handleApns(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "register":
      dartReady = true
      UNUserNotificationCenter.current().requestAuthorization(
        options: [.alert, .badge, .sound]
      ) { _, _ in
        DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
      }
      result(nil)
    case "token":
      if let token = apnsToken {
        result(token)
      } else {
        tokenWaiters.append(result)
      }
    case "launchRoomId":
      result(pendingRoomId)
      pendingRoomId = nil
    case "unregister":
      UIApplication.shared.unregisterForRemoteNotifications()
      apnsToken = nil
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    let changed = token != apnsToken
    apnsToken = token
    let waiters = tokenWaiters
    tokenWaiters.removeAll()
    waiters.forEach { $0(token) }
    if changed && dartReady && waiters.isEmpty {
      apnsChannel?.invokeMethod("token", arguments: token)
    }
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    NSLog("Kosta Daily APNs registration failed: \(error.localizedDescription)")
    let waiters = tokenWaiters
    tokenWaiters.removeAll()
    waiters.forEach { $0(nil) }
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }

  // Chat pushes while the app is open: the in-app socket already notifies
  // (and knows which chat is on screen), so don't show a second banner.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if notification.request.trigger is UNPushNotificationTrigger {
      completionHandler([])
      return
    }
    super.userNotificationCenter(
      center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let request = response.notification.request
    if request.trigger is UNPushNotificationTrigger {
      if let room = Self.roomId(from: request.content.userInfo) {
        if dartReady, let channel = apnsChannel {
          channel.invokeMethod("openRoom", arguments: room)
        } else {
          pendingRoomId = room
        }
      }
      completionHandler()
      return
    }
    // Local notifications belong to flutter_local_notifications.
    super.userNotificationCenter(
      center, didReceive: response, withCompletionHandler: completionHandler)
  }

  private static func roomId(from info: [AnyHashable: Any]) -> Int? {
    if let n = info["roomId"] as? Int { return n }
    if let n = info["roomId"] as? NSNumber { return n.intValue }
    if let s = info["roomId"] as? String { return Int(s) }
    return nil
  }
}
