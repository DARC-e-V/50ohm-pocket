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
    let registrar = engineBridge.applicationRegistrar
    let messenger = registrar.messenger()
    registrar.register(NativePdfViewFactory(messenger: messenger), withId: "de.darc.50ohm/ios-pdf")
    FlutterMethodChannel(name: "de.darc.50ohm/pdf-support", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "isSupported": result(true)
        case "prepareAsset":
          guard let asset = call.arguments as? String,
                asset.hasPrefix("assets/pdf/"), !asset.contains(".."), asset.hasSuffix(".pdf"),
                let path = Bundle.main.path(forResource: FlutterDartProject.lookupKey(forAsset: asset), ofType: nil) else {
            result(FlutterError(code: "asset_failed", message: "PDF asset could not be read", details: nil))
            return
          }
          result(path)
        default: result(FlutterMethodNotImplemented)
        }
      }
  }
}
