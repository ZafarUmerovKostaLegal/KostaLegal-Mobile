import Flutter
import XCTest

@testable import Runner

private let start = Date(timeIntervalSince1970: 1_800_000_000)

@available(iOS 16.2, *)
private func makeState(
  paused: Bool = false, elapsed: Int = 0
) -> TimerActivityAttributes.ContentState {
  TimerActivityAttributes.ContentState(
    title: "Проект", subtitle: "Задача", paused: paused, startedAt: start,
    elapsedSeconds: elapsed)
}

@available(iOS 16.2, *)
final class TimerActivityStateTests: XCTestCase {
  func testReadsEverythingSentByFlutter() throws {
    let state = try XCTUnwrap(
      TimerActivityAttributes.ContentState(arguments: [
        "id": "e1",
        "title": "Проект",
        "subtitle": "Задача",
        "paused": true,
        "elapsedSeconds": NSNumber(value: 90),
        "startedAtMs": NSNumber(value: Int64(1_800_000_000_000)),
      ]))
    XCTAssertEqual(state, makeState(paused: true, elapsed: 90))
  }

  func testUsesDefaultsForOptionalFields() throws {
    let state = try XCTUnwrap(
      TimerActivityAttributes.ContentState(arguments: [
        "startedAtMs": NSNumber(value: Int64(1_800_000_000_000))
      ]))
    XCTAssertEqual(state.title, "")
    XCTAssertEqual(state.subtitle, "")
    XCTAssertFalse(state.paused)
    XCTAssertEqual(state.elapsedSeconds, 0)
  }

  func testRejectsArgumentsWithoutStartTime() {
    XCTAssertNil(TimerActivityAttributes.ContentState(arguments: ["title": "Проект"]))
  }

  func testPauseFreezesElapsedTime() {
    let paused = makeState().changing(paused: true, at: start.addingTimeInterval(125))
    XCTAssertTrue(paused.paused)
    XCTAssertEqual(paused.elapsedSeconds, 125)
    XCTAssertEqual(paused.title, "Проект")
  }

  func testPauseBeforeStartNeverGoesNegative() {
    let paused = makeState().changing(paused: true, at: start.addingTimeInterval(-10))
    XCTAssertEqual(paused.elapsedSeconds, 0)
  }

  func testResumeContinuesFromElapsedTime() {
    let now = start.addingTimeInterval(1000)
    let resumed = makeState(paused: true, elapsed: 125).changing(paused: false, at: now)
    XCTAssertFalse(resumed.paused)
    XCTAssertEqual(now.timeIntervalSince(resumed.startedAt), 125, accuracy: 0.001)
  }

  func testTimeOnPauseIsNotCounted() {
    let state = makeState()
      .changing(paused: true, at: start.addingTimeInterval(60))
      .changing(paused: false, at: start.addingTimeInterval(600))
      .changing(paused: true, at: start.addingTimeInterval(630))
    XCTAssertEqual(state.elapsedSeconds, 90)
  }

  func testRepeatedPauseKeepsElapsedTime() {
    let paused = makeState(paused: true, elapsed: 40)
    XCTAssertEqual(paused.changing(paused: true, at: start.addingTimeInterval(500)), paused)
  }

  func testElapsedTextFormats() {
    XCTAssertEqual(makeState(elapsed: -5).elapsedText, "0:00")
    XCTAssertEqual(makeState(elapsed: 9).elapsedText, "0:09")
    XCTAssertEqual(makeState(elapsed: 3599).elapsedText, "59:59")
    XCTAssertEqual(makeState(elapsed: 3600).elapsedText, "1:00:00")
    XCTAssertEqual(makeState(elapsed: 36_065).elapsedText, "10:01:05")
  }
}

final class TimerActivityLinkTests: XCTestCase {
  func testStopLinkKeepsTimerId() throws {
    for id in ["e1", "te_1800000000000", "a b&c=d?e"] {
      let url = try XCTUnwrap(TimerActivityLink.stop(timerId: id))
      XCTAssertEqual(url.scheme, "com.kostalegal.tickets")
      XCTAssertEqual(TimerActivityLink.timerId(from: url), id)
    }
  }

  func testIgnoresOtherLinks() throws {
    for text in [
      "msauth.com.kostalegal.tickets://auth/callback?id=e1",
      "com.kostalegal.tickets://auth?id=e1",
      "https://timer-stop?id=e1",
      "com.kostalegal.tickets://timer-stop",
    ] {
      let url = try XCTUnwrap(URL(string: text))
      XCTAssertNil(TimerActivityLink.timerId(from: url), text)
    }
  }

  func testAppRegistersStopLinkScheme() throws {
    let types = try XCTUnwrap(
      Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
    let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
    let scheme = try XCTUnwrap(TimerActivityLink.stop(timerId: "e1")?.scheme)
    XCTAssertTrue(schemes.contains(scheme))
  }
}

@MainActor
final class TimerActivityActionsTests: XCTestCase {
  override func setUp() async throws {
    TimerActivityActions.clear()
  }

  override func tearDown() async throws {
    TimerActivityActions.clear()
  }

  private func takeTypes() -> [String] {
    TimerActivityActions.take().compactMap { ($0 as? [String: Any])?["type"] as? String }
  }

  func testKeepsOrderAndEmptiesAfterReading() throws {
    TimerActivityActions.append(.pause, timerId: "e1", at: start)
    TimerActivityActions.append(.resume, timerId: "e1", at: start.addingTimeInterval(5))
    let actions = TimerActivityActions.take().compactMap { $0 as? [String: Any] }
    XCTAssertEqual(actions.map { $0["type"] as? String }, ["pause", "resume"])
    XCTAssertEqual(actions.map { $0["id"] as? String }, ["e1", "e1"])
    XCTAssertEqual(actions.map { $0["atMs"] as? Int }, [1_800_000_000_000, 1_800_000_005_000])
    XCTAssertTrue(TimerActivityActions.take().isEmpty)
  }

  func testStopQueuesPauseThenStopAtTheSameMoment() throws {
    guard #available(iOS 16.2, *) else { throw XCTSkip("iOS 16.2 is required") }
    let pinged = expectation(forNotification: .timerActivityActionsPending, object: nil)
    TimerActivityControl.stop(timerId: "missing")
    let actions = TimerActivityActions.take().compactMap { $0 as? [String: Any] }
    XCTAssertEqual(actions.map { $0["type"] as? String }, ["pause", "stop"])
    XCTAssertEqual(actions.first?["atMs"] as? Int, actions.last?["atMs"] as? Int)
    wait(for: [pinged], timeout: 1)
  }

  func testPauseWithoutActivityQueuesNothing() async throws {
    guard #available(iOS 16.2, *) else { throw XCTSkip("iOS 16.2 is required") }
    await TimerActivityControl.setPaused(true, timerId: "missing")
    XCTAssertEqual(takeTypes(), [])
  }
}

@MainActor
final class TimerActivityChannelTests: XCTestCase {
  private let codec = FlutterStandardMethodCodec.sharedInstance()
  private var messenger: FakeMessenger!
  private var channel: TimerActivityChannel!

  override func setUp() async throws {
    TimerActivityActions.clear()
    messenger = FakeMessenger()
    channel = TimerActivityChannel(messenger: messenger)
  }

  override func tearDown() async throws {
    channel = nil
    messenger = nil
    TimerActivityActions.clear()
  }

  func testTakeActionsReturnsQueuedPresses() throws {
    TimerActivityActions.append(.pause, timerId: "e1", at: start)
    let handler = try XCTUnwrap(messenger.handlers["kosta_legal/timer_activity"])
    var reply: Data?
    handler(
      codec.encode(FlutterMethodCall(methodName: "takeActions", arguments: nil))
    ) { reply = $0 }
    let actions = codec.decodeEnvelope(try XCTUnwrap(reply)) as? [[String: Any]]
    XCTAssertEqual(actions?.count, 1)
    XCTAssertEqual(actions?.first?["id"] as? String, "e1")
    XCTAssertEqual(actions?.first?["type"] as? String, "pause")
    XCTAssertEqual(actions?.first?["atMs"] as? Int, 1_800_000_000_000)
    XCTAssertTrue(TimerActivityActions.take().isEmpty)
  }

  func testIslandPressPingsFlutter() throws {
    NotificationCenter.default.post(name: .timerActivityActionsPending, object: nil)
    let message = try XCTUnwrap(messenger.sent["kosta_legal/timer_activity"])
    XCTAssertEqual(codec.decodeMethodCall(message).method, "actionsPending")
  }
}

final class TimerActivityBundleTests: XCTestCase {
  func testAppSupportsLiveActivities() {
    XCTAssertEqual(
      Bundle.main.object(forInfoDictionaryKey: "NSSupportsLiveActivities") as? Bool, true)
  }

  func testWidgetExtensionIsEmbedded() throws {
    let plugins = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
    let widget = try XCTUnwrap(
      Bundle(url: plugins.appendingPathComponent("TimerActivity.appex")))
    let appId = try XCTUnwrap(Bundle.main.bundleIdentifier)
    XCTAssertEqual(widget.bundleIdentifier, "\(appId).TimerActivity")
  }
}

private final class FakeMessenger: NSObject, FlutterBinaryMessenger {
  var handlers: [String: FlutterBinaryMessageHandler] = [:]
  var sent: [String: Data] = [:]

  func send(onChannel channel: String, message: Data?) {
    sent[channel] = message
  }

  func send(
    onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?
  ) {
    sent[channel] = message
  }

  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    handlers[channel] = handler
    return 0
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}
