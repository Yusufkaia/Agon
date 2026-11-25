import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Joint order shared with ios/Runner/AppDelegate.swift (PoseExtractor.joints).
abstract final class J {
  static const nose = 0, lEye = 1, rEye = 2, lEar = 3, rEar = 4;
  static const neck = 5, lShoulder = 6, rShoulder = 7, lElbow = 8, rElbow = 9, lWrist = 10, rWrist = 11;
  static const root = 12, lHip = 13, rHip = 14, lKnee = 15, rKnee = 16, lAnkle = 17, rAnkle = 18;
  static const count = 19;

  /// Bones drawn in the skeleton overlay.
  static const bones = [
    [nose, neck], [neck, lShoulder], [neck, rShoulder], [lShoulder, lElbow], [lElbow, lWrist],
    [rShoulder, rElbow], [rElbow, rWrist], [neck, root], [root, lHip], [root, rHip],
    [lHip, lKnee], [lKnee, lAnkle], [rHip, rKnee], [rKnee, rAnkle],
  ];
}

/// One sampled video frame: the biggest person's joints (pixels, origin
/// top-left; null = not detected) and how many people Vision saw.
class PoseFrame {
  const PoseFrame({required this.t, required this.people, required this.joints});
  final double t;
  final int people;
  final List<Offset?> joints;

  bool get hasPerson => joints.whereType<Offset>().length >= 8;
  Offset? operator [](int j) => joints[j];

  /// Midpoint of two joints, or the one that exists.
  Offset? mid(int a, int b) {
    final p = joints[a], q = joints[b];
    if (p != null && q != null) return Offset((p.dx + q.dx) / 2, (p.dy + q.dy) / 2);
    return p ?? q;
  }
}

class PoseTrack {
  const PoseTrack({required this.fps, required this.width, required this.height, required this.duration, required this.frames});
  final double fps;
  final double width;
  final double height;
  final double duration;
  final List<PoseFrame> frames;

  static const minConfidence = 0.3;

  static PoseTrack fromMap(Map<Object?, Object?> m) {
    final frames = <PoseFrame>[];
    for (final f in (m['frames'] as List? ?? const [])) {
      final fm = (f as Map).cast<Object?, Object?>();
      final flat = (fm['j'] as List?)?.cast<num>();
      final joints = List<Offset?>.filled(J.count, null);
      if (flat != null && flat.length >= J.count * 3) {
        for (var i = 0; i < J.count; i++) {
          if (flat[i * 3 + 2] >= minConfidence) joints[i] = Offset(flat[i * 3].toDouble(), flat[i * 3 + 1].toDouble());
        }
      }
      frames.add(PoseFrame(t: (fm['t'] as num).toDouble(), people: (fm['people'] as num?)?.toInt() ?? 0, joints: joints));
    }
    return PoseTrack(
      fps: (m['fps'] as num?)?.toDouble() ?? 15,
      width: (m['width'] as num?)?.toDouble() ?? 0,
      height: (m['height'] as num?)?.toDouble() ?? 0,
      duration: (m['duration'] as num?)?.toDouble() ?? 0,
      frames: frames,
    );
  }

  Map<String, Object?> toMap() => {
        'fps': fps,
        'width': width,
        'height': height,
        'duration': duration,
        'frames': [
          for (final f in frames)
            {
              't': f.t,
              'people': f.people,
              if (f.hasPerson)
                'j': [
                  for (final p in f.joints) ...(p == null ? [0, 0, 0] : [_r(p.dx), _r(p.dy), 1]),
                ],
            },
        ],
      };

  static double _r(double v) => (v * 10).roundToDouble() / 10;

  /// Frame closest to [t] (for the overlay).
  PoseFrame? at(double t) {
    if (frames.isEmpty) return null;
    final i = ((t) * fps).round().clamp(0, frames.length - 1);
    return frames[i];
  }

  /// Saved next to the video so the report can draw the skeleton later.
  static String sidecarPath(String videoPath) => '$videoPath.pose.json';

  Future<void> save(String videoPath) => File(sidecarPath(videoPath)).writeAsString(jsonEncode(toMap()));

  static Future<PoseTrack?> load(String videoPath) async {
    final f = File(sidecarPath(videoPath));
    if (!f.existsSync()) return null;
    try {
      return fromMap(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }
}

/// Where poses come from: the iOS Vision channel in the app, fakes in tests.
abstract class PoseSource {
  Future<PoseTrack?> analyze(String videoPath);
}

class VisionPoseSource implements PoseSource {
  const VisionPoseSource();
  static const _channel = MethodChannel('agon/pose');

  @override
  Future<PoseTrack?> analyze(String videoPath) async {
    try {
      final m = await _channel.invokeMethod<Map<Object?, Object?>>('analyzeVideo', {'path': videoPath, 'fps': 15});
      return m == null ? null : PoseTrack.fromMap(m);
    } on PlatformException catch (e) {
      debugPrint('Pose failed: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// Angle ABC at B, in degrees (0–180).
double angleAt(Offset a, Offset b, Offset c) {
  final v1 = a - b, v2 = c - b;
  final d = v1.distance * v2.distance;
  if (d == 0) return 0;
  final cos = ((v1.dx * v2.dx + v1.dy * v2.dy) / d).clamp(-1.0, 1.0);
  return math.acos(cos) * 180 / math.pi;
}

/// Lean of the segment from [lower] to [upper] away from vertical, degrees.
double leanFromVertical(Offset lower, Offset upper) {
  final v = upper - lower;
  if (v.distance == 0) return 0;
  return (math.atan2(v.dx.abs(), -v.dy) * 180 / math.pi).abs();
}
