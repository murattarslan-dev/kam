import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Bildirim izni kapalıysa oyunun telefon ayarlarını açar (push_service.dart).
    let push = FlutterMethodChannel(
      name: "kam/push",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    push.setMethodCallHandler { call, result in
      guard call.method == "openSettings" else {
        result(FlutterMethodNotImplemented)
        return
      }
      var address = UIApplication.openSettingsURLString
      if #available(iOS 16.0, *) {
        address = UIApplication.openNotificationSettingsURLString
      }
      if let url = URL(string: address) {
        UIApplication.shared.open(url)
      }
      result(nil)
    }
  }
}
