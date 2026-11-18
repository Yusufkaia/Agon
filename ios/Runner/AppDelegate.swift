import AVFoundation
import Flutter
import UIKit
import Vision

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

    // AI Analiz (A3): on-device body pose with Apple Vision. Nothing leaves the phone.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AgonPose") {
      let channel = FlutterMethodChannel(name: "agon/pose", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "analyzeVideo",
              let args = call.arguments as? [String: Any],
              let path = args["path"] as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        let fps = (args["fps"] as? NSNumber)?.doubleValue ?? 15
        Task.detached(priority: .userInitiated) {
          do {
            let track = try await PoseExtractor.analyze(url: URL(fileURLWithPath: path), fps: fps)
            await MainActor.run { result(track) }
          } catch {
            await MainActor.run {
              result(FlutterError(code: "pose_failed", message: error.localizedDescription, details: nil))
            }
          }
        }
      }
    }
  }
}

// MARK: - Body pose (Vision)

/// Samples the video at `fps`, runs `VNDetectHumanBodyPoseRequest` on every
/// frame and returns, per frame, the biggest person's 19 joints in pixel
/// coordinates (origin top-left) plus how many people were seen.
enum PoseExtractor {
  /// Order shared with lib/features/analysis/pose/pose_track.dart.
  static let joints: [VNHumanBodyPoseObservation.JointName] = [
    .nose, .leftEye, .rightEye, .leftEar, .rightEar,
    .neck, .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist,
    .root, .leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle,
  ]

  static func analyze(url: URL, fps: Double) async throws -> [String: Any] {
    let asset = AVURLAsset(url: url)
    let duration = try await asset.load(.duration).seconds
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 720, height: 720)
    let tolerance = CMTime(seconds: 0.5 / fps, preferredTimescale: 600)
    generator.requestedTimeToleranceBefore = tolerance
    generator.requestedTimeToleranceAfter = tolerance

    var frames: [[String: Any]] = []
    var width = 0.0, height = 0.0
    let step = 1.0 / max(1, min(fps, 30))
    var t = 0.0
    while t < duration && frames.count < 600 {
      let cg = try await generator.image(at: CMTime(seconds: t, preferredTimescale: 600)).image
      width = Double(cg.width)
      height = Double(cg.height)
      let request = VNDetectHumanBodyPoseRequest()
      try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
      let people = request.results ?? []
      var frame: [String: Any] = ["t": t, "people": people.count]
      if let best = people.max(by: { area($0) < area($1) }),
         let points = try? best.recognizedPoints(.all) {
        var flat: [Double] = []
        for j in joints {
          if let p = points[j], p.confidence > 0.1 {
            flat += [Double(p.location.x) * width, (1 - Double(p.location.y)) * height, Double(p.confidence)]
          } else {
            flat += [0, 0, 0]
          }
        }
        frame["j"] = flat
      }
      frames.append(frame)
      t += step
    }
    return ["fps": 1 / step, "width": width, "height": height, "duration": duration, "frames": frames]
  }

  /// Bounding-box area of the confident joints (bigger = closer = the athlete).
  private static func area(_ o: VNHumanBodyPoseObservation) -> Double {
    guard let pts = try? o.recognizedPoints(.all).values.filter({ $0.confidence > 0.3 }), !pts.isEmpty else { return 0 }
    let xs = pts.map { $0.location.x }, ys = pts.map { $0.location.y }
    return Double((xs.max()! - xs.min()!) * (ys.max()! - ys.min()!))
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
