// macOS copy of PoseExtractor in ios/Runner/AppDelegate.swift (same joints, same output map).
// Used only by tool/sim_pose.py: Vision body pose does not run in the iOS Simulator
// ("Unable to setup request" / "No available compute device"), so simulator builds ask the
// Mac to run the very same Apple Vision request on the same video file.
//
// usage: pose <video> <fps>   → JSON on stdout
import AVFoundation
import Foundation
import Vision

let joints: [VNHumanBodyPoseObservation.JointName] = [
  .nose, .leftEye, .rightEye, .leftEar, .rightEar,
  .neck, .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist,
  .root, .leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle,
]

func area(_ o: VNHumanBodyPoseObservation) -> Double {
  guard let pts = try? o.recognizedPoints(.all).values.filter({ $0.confidence > 0.3 }), !pts.isEmpty else { return 0 }
  let xs = pts.map { $0.location.x }, ys = pts.map { $0.location.y }
  return Double((xs.max()! - xs.min()!) * (ys.max()! - ys.min()!))
}

func analyze(url: URL, fps: Double) async throws -> [String: Any] {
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

let args = CommandLine.arguments
guard args.count >= 3, let fps = Double(args[2]) else {
  FileHandle.standardError.write("usage: pose <video> <fps>\n".data(using: .utf8)!)
  exit(2)
}
let done = DispatchSemaphore(value: 0)
Task {
  do {
    let track = try await analyze(url: URL(fileURLWithPath: args[1]), fps: fps)
    FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: track))
  } catch {
    FileHandle.standardError.write("\(error)\n".data(using: .utf8)!)
    exit(1)
  }
  done.signal()
}
done.wait()
