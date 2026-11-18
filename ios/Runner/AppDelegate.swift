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

    // Native Liquid Glass surface used behind Flutter content (tab bar, pills).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AgonLiquidGlass") {
      registrar.register(
        LiquidGlassViewFactory(messenger: registrar.messenger()),
        withId: "agon/liquid_glass"
      )
    }

    // Device signals used to tone down effects (Low Power Mode).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AgonDevice") {
      let channel = FlutterMethodChannel(name: "agon/device", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "isLowPowerMode":
          result(ProcessInfo.processInfo.isLowPowerModeEnabled)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}

// MARK: - Liquid Glass platform view

/// Creates native glass views. On iOS 26+ this is the real `UIGlassEffect`
/// (Liquid Glass); on older iOS it falls back to a dark system material blur.
final class LiquidGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    LiquidGlassPlatformView(frame: frame, args: args as? [String: Any] ?? [:])
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

final class LiquidGlassPlatformView: NSObject, FlutterPlatformView {
  private let container: UIView

  init(frame: CGRect, args: [String: Any]) {
    container = UIView(frame: frame)
    container.backgroundColor = .clear
    container.isUserInteractionEnabled = false
    super.init()

    let radius = CGFloat((args["cornerRadius"] as? NSNumber)?.doubleValue ?? 28)
    let tintAlpha = CGFloat((args["tintAlpha"] as? NSNumber)?.doubleValue ?? 0.0)

    let effect: UIVisualEffect
    if #available(iOS 26.0, *) {
      let glass = UIGlassEffect(style: .regular)
      if tintAlpha > 0 {
        glass.tintColor = UIColor.black.withAlphaComponent(tintAlpha)
      }
      effect = glass
    } else {
      effect = UIBlurEffect(style: .systemUltraThinMaterialDark)
    }

    let effectView = UIVisualEffectView(effect: effect)
    effectView.frame = container.bounds
    effectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    effectView.layer.cornerRadius = radius
    effectView.layer.cornerCurve = .continuous
    effectView.clipsToBounds = true
    effectView.isUserInteractionEnabled = false
    container.addSubview(effectView)
  }

  func view() -> UIView { container }
}
