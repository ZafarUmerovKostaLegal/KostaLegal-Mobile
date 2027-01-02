import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    stopTimer(from: connectionOptions.urlContexts)
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    stopTimer(from: URLContexts)
    super.scene(scene, openURLContexts: URLContexts)
  }

  private func stopTimer(from contexts: Set<UIOpenURLContext>) {
    guard #available(iOS 16.2, *) else { return }
    for context in contexts {
      if let timerId = TimerActivityLink.timerId(from: context.url) {
        TimerActivityControl.stop(timerId: timerId)
      }
    }
  }
}
