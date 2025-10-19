import UIKit
import Flutter
import flutter_background_fetch

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)
        BackgroundFetchPlugin.register(with: self.registrar(forPlugin: "flutter_background_fetch")!)
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
}