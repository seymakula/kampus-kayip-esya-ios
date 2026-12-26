import Flutter
import UIKit
import UserNotifications
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Yerel bildirimler uygulama öndeyken de görünsün (flutter_local_notifications).
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate

    // Arka plan bildirim kontrolü (workmanager, BGAppRefreshTask). Görev adı
    // Info.plist'teki BGTaskSchedulerPermittedIdentifiers ve Dart'taki
    // backgroundCheckTask ile aynı. Arka plan motorunda eklentiler (Keychain,
    // yerel bildirim) de kayıtlı olsun.
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "tr.edu.ankara.kampusKayipEsya.bildirimKontrol",
      earliestBeginInSeconds: 900
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
