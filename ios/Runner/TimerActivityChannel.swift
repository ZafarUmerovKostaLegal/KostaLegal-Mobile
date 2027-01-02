import ActivityKit
import Flutter
import Foundation

final class TimerActivityChannel {
  private let channel: FlutterMethodChannel
  private var observer: NSObjectProtocol?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "kosta_legal/timer_activity", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      Self.handle(call, result: result)
    }
    observer = NotificationCenter.default.addObserver(
      forName: .timerActivityActionsPending, object: nil, queue: .main
    ) { [weak self] _ in
      self?.channel.invokeMethod("actionsPending", arguments: nil)
    }
  }

  deinit {
    if let observer { NotificationCenter.default.removeObserver(observer) }
  }

  private static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "takeActions":
      result(TimerActivityActions.take())
    case "sync":
      guard #available(iOS 16.2, *), let args = call.arguments as? [String: Any] else {
        result(nil)
        return
      }
      Task { @MainActor in
        await sync(args)
        result(nil)
      }
    case "end":
      TimerActivityActions.clear()
      guard #available(iOS 16.2, *) else {
        result(nil)
        return
      }
      Task { @MainActor in
        for activity in Activity<TimerActivityAttributes>.activities {
          await activity.end(nil, dismissalPolicy: .immediate)
        }
        result(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.2, *)
  @MainActor
  private static func sync(_ args: [String: Any]) async {
    guard
      let id = args["id"] as? String,
      let startedAtMs = (args["startedAtMs"] as? NSNumber)?.doubleValue
    else { return }
    let state = TimerActivityAttributes.ContentState(
      title: args["title"] as? String ?? "",
      subtitle: args["subtitle"] as? String ?? "",
      paused: args["paused"] as? Bool ?? false,
      startedAt: Date(timeIntervalSince1970: startedAtMs / 1000),
      elapsedSeconds: (args["elapsedSeconds"] as? NSNumber)?.intValue ?? 0)
    let content = ActivityContent(state: state, staleDate: nil)

    var current: Activity<TimerActivityAttributes>?
    for activity in Activity<TimerActivityAttributes>.activities {
      let alive = activity.activityState == .active || activity.activityState == .stale
      if current == nil, alive, activity.attributes.timerId == id {
        current = activity
      } else {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
    }
    if let current {
      await current.update(content)
      return
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      _ = try Activity.request(
        attributes: TimerActivityAttributes(timerId: id), content: content, pushType: nil)
    } catch {
      NSLog("Timer Live Activity request failed: \(error.localizedDescription)")
    }
  }
}
