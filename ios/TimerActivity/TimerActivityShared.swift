import ActivityKit
import AppIntents
import Foundation

@available(iOS 16.2, *)
struct TimerActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var title: String
    var subtitle: String
    var paused: Bool
    var startedAt: Date
    var elapsedSeconds: Int
  }

  var timerId: String
}

extension Notification.Name {
  static let timerActivityActionsPending = Notification.Name("timerActivityActionsPending")
}

enum TimerActivityAction: String {
  case pause
  case resume
  case stop
}

enum TimerActivityActions {
  private static let key = "timer_activity_pending_actions"

  static func append(_ action: TimerActivityAction, timerId: String, at date: Date) {
    var actions = UserDefaults.standard.array(forKey: key) ?? []
    actions.append([
      "id": timerId,
      "type": action.rawValue,
      "atMs": Int(date.timeIntervalSince1970 * 1000),
    ] as [String: Any])
    UserDefaults.standard.set(actions, forKey: key)
  }

  static func take() -> [Any] {
    let actions = UserDefaults.standard.array(forKey: key) ?? []
    clear()
    return actions
  }

  static func clear() {
    UserDefaults.standard.removeObject(forKey: key)
  }
}

enum TimerActivityLink {
  private static let scheme = "com.kostalegal.tickets"
  private static let host = "timer-stop"

  static func stop(timerId: String) -> URL? {
    var parts = URLComponents()
    parts.scheme = scheme
    parts.host = host
    parts.queryItems = [URLQueryItem(name: "id", value: timerId)]
    return parts.url
  }

  static func timerId(from url: URL) -> String? {
    guard
      let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
      parts.scheme == scheme,
      parts.host == host
    else { return nil }
    return parts.queryItems?.first { $0.name == "id" }?.value
  }
}

@available(iOS 16.2, *)
@MainActor
enum TimerActivityControl {
  static func setPaused(_ pause: Bool, timerId: String) async {
    guard let activity = find(timerId), activity.content.state.paused != pause else { return }
    let now = Date()
    TimerActivityActions.append(pause ? .pause : .resume, timerId: timerId, at: now)
    await show(activity, paused: pause, at: now)
    notify()
  }

  static func stop(timerId: String) {
    let now = Date()
    let activity = find(timerId)
    TimerActivityActions.append(.pause, timerId: timerId, at: now)
    TimerActivityActions.append(.stop, timerId: timerId, at: now)
    notify()
    if let activity, !activity.content.state.paused {
      Task { await show(activity, paused: true, at: now) }
    }
  }

  private static func find(_ timerId: String) -> Activity<TimerActivityAttributes>? {
    Activity<TimerActivityAttributes>.activities.first { $0.attributes.timerId == timerId }
  }

  private static func show(
    _ activity: Activity<TimerActivityAttributes>, paused: Bool, at now: Date
  ) async {
    var state = activity.content.state
    if paused {
      state.elapsedSeconds = max(0, Int(now.timeIntervalSince(state.startedAt)))
    } else {
      state.startedAt = now.addingTimeInterval(-Double(state.elapsedSeconds))
    }
    state.paused = paused
    await activity.update(ActivityContent(state: state, staleDate: nil))
  }

  private static func notify() {
    NotificationCenter.default.post(name: .timerActivityActionsPending, object: nil)
  }
}

@available(iOS 17.0, *)
struct TimerPauseIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Пауза таймера"
  static var isDiscoverable: Bool { false }

  @Parameter(title: "Таймер")
  var timerId: String

  @Parameter(title: "Пауза")
  var pause: Bool

  init() {}

  init(timerId: String, pause: Bool) {
    self.timerId = timerId
    self.pause = pause
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    await TimerActivityControl.setPaused(pause, timerId: timerId)
    return .result()
  }
}
