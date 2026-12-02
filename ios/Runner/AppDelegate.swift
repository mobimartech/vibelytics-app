import Flutter
import UIKit
import UserNotifications
import workmanager_apple
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    NSLog("[Vibelytics] Native launch started")
    UNUserNotificationCenter.current().delegate = self

    NSLog("[Vibelytics] Workmanager launch handler registration started")
    WorkmanagerPlugin.registerLaunchHandlers()
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      NSLog("[Vibelytics] Workmanager background plugin registration started")
      GeneratedPluginRegistrant.register(with: registry)
      NSLog("[Vibelytics] Workmanager background plugin registration completed")
    }
    NSLog("[Vibelytics] Workmanager launch handler registration completed")

    NSLog("[Vibelytics] Flutter application delegate launch started")
    let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    NSLog("[Vibelytics] Flutter application delegate launch completed: %d", result ? 1 : 0)
    return result
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    NSLog("[Vibelytics] Implicit engine initialization started")
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      NSLog("[Vibelytics] Notification background plugin registration started")
      GeneratedPluginRegistrant.register(with: registry)
      NSLog("[Vibelytics] Notification background plugin registration completed")
    }
    NSLog("[Vibelytics] Main plugin registration started")
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    NSLog("[Vibelytics] Main plugin registration completed")
  }
}
