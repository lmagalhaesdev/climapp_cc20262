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

    let countryChannel = FlutterMethodChannel(
      name: "br.dev.yago.climapp/device",
      binaryMessenger: engineBridge.engine.binaryMessenger
    )
    countryChannel.setMethodCallHandler { call, result in
      guard call.method == "getDeviceCountry" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(Locale.current.regionCode?.uppercased() ?? "")
    }
  }
}
