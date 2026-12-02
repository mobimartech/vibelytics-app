import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    NSLog("[Vibelytics] Scene connection started")
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    NSLog("[Vibelytics] Scene connection completed")
  }
}
