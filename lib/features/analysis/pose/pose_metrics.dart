import 'dart:math' as math;
import 'dart:ui';

import '../../../data/analysis_models.dart';
import 'pose_track.dart';

/// What the body-pose track says about one attempt: measured metrics, the
/// moment of each phase, and whether the clip is usable at all.
class PoseAnalysis {
  const PoseAnalysis({
    required this.metrics,
    required this.phaseTimes,
    required this.detectedRatio,
    required this.crowded,
  });

  /// Metric id → measured value (only the skill's metrics that could be measured).
  final Map<String, double> metrics;

  /// Phase id → second in the video.
  final Map<String, double> phaseTimes;

  /// Share of frames with a detected person (0–1).
  final double detectedRatio;

  /// Two or more people in most frames.
  final bool crowded;

  bool get usable => detectedRatio >= 0.3 && !crowded;
}

/// How each move is timed from the skeleton.
enum _Motion { kick, header, shot, jumpHit, overhead, swing }

_Motion _motionFor(String skillId) => switch (skillId) {
      'football.header' => _Motion.header,
      final s when s.startsWith('football.') => _Motion.kick,
      'basketball.free_throw' || 'basketball.jump_shot' || 'volleyball.set' => _Motion.shot,
      'basketball.layup' || 'basketball.rebound' || 'volleyball.spike' => _Motion.jumpHit,
      'tennis.serve' || 'volleyball.serve' => _Motion.overhead,
      _ => _Motion.swing,
    };

abstract final class PoseMetrics {
  /// Real height assumed when converting a jump to centimetres, until the
  /// user can enter their own height (shown as an estimate).
  static const assumedStatureCm = 175.0;

  static PoseAnalysis analyze(AnalysisSkill skill, PoseTrack track) {
    final frames = track.frames;
    if (frames.isEmpty) {
      return const PoseAnalysis(metrics: {}, phaseTimes: {}, detectedRatio: 0, crowded: false);
    }
    final withPerson = frames.where((f) => f.hasPerson).length;
    final crowdFrames = frames.where((f) => f.people >= 2).length;
    final ratio = withPerson / frames.length;
    final crowded = crowdFrames > frames.length * 0.5;
    if (ratio < 0.3 || crowded) {
      return PoseAnalysis(metrics: const {}, phaseTimes: const {}, detectedRatio: ratio, crowded: crowded);
    }
    final ctx = _Ctx(track);
    final ev = _events(_motionFor(skill.id), ctx);
    final metrics = <String, double>{};
    for (final m in skill.metrics) {
      final v = _metric(m.id, ctx, ev);
      if (v != null && v.isFinite) metrics[m.id] = double.parse(v.toStringAsFixed(m.unit == 'sn' ? 2 : 0));
    }
    final times = <String, double>{};
    for (final p in skill.phases) {
      final t = ev.phaseTime(p.id);
      if (t != null) times[p.id] = double.parse(t.clamp(0, track.duration).toStringAsFixed(1));
    }
    return PoseAnalysis(metrics: metrics, phaseTimes: times, detectedRatio: ratio, crowded: false);
  }

  static double? _metric(String id, _Ctx c, _Events e) {
    switch (id) {
      case 'plant_knee':
        final f = c.frame(e.contact);
        final side = e.plantLeft;
        if (f == null || side == null) return null;
        return c.knee(f, left: side);
      case 'trunk_lean':
        final f = c.frame(e.contact ?? e.release);
        final hip = f?.mid(J.lHip, J.rHip), neck = f?[J.neck];
        if (hip == null || neck == null) return null;
        return leanFromVertical(hip, neck);
      case 'approach_steps':
        return e.steps?.toDouble();
      case 'elbow':
        return e.elbow;
      case 'knee_bend':
        return e.minKnee;
      case 'release_time':
        if (e.release == null || e.load == null || e.release! <= e.load!) return null;
        return e.release! - e.load!;
      case 'jump_height':
        final rise = c.hipRise();
        if (rise == null || c.stature == null) return null;
        return rise / c.stature! * assumedStatureCm;
      case 'contact_height':
        final f = c.frame(e.contact ?? e.release);
        final w = e.hitLeft == null ? null : f?[e.hitLeft! ? J.lWrist : J.rWrist];
        final floor = c.floorY;
        if (w == null || floor == null || c.stature == null) return null;
        return (floor - w.dy) / c.stature! * 100;
    }
    return null;
  }

  static _Events _events(_Motion motion, _Ctx c) {
    final e = _Events(c.track.duration);
    switch (motion) {
      case _Motion.kick:
        // Contact = the kicking ankle's fastest moment; the other leg is the plant leg.
        final l = c.peakSpeed(J.lAnkle), r = c.peakSpeed(J.rAnkle);
        if (l == null && r == null) break;
        final leftKicks = r == null || (l != null && l.$2 >= r.$2);
        e.contact = (leftKicks ? l : r)!.$1;
        e.plantLeft = !leftKicks;
        e.steps = c.steps(until: e.contact!);
        e.start = c.motionStart();
        e.plant = math.max(e.start ?? 0, e.contact! - 0.12);
      case _Motion.header:
        e.contact = c.hipPeakTime();
        e.start = e.contact == null ? null : math.max(0, e.contact! - 0.6);
        e.landing = c.landingAfter(e.contact);
      case _Motion.shot:
        final h = c.wristPeak();
        if (h == null) break;
        e.release = h.$1;
        e.hitLeft = h.$2;
        e.load = c.minKneeTime(before: e.release!);
        e.minKnee = c.minKnee(before: e.release!);
        e.elbow = c.minElbow(left: e.hitLeft!, from: e.release! - 0.6, to: e.release!);
        e.landing = c.landingAfter(e.release);
      case _Motion.jumpHit:
        final h = c.wristPeak();
        if (h == null) break;
        e.contact = h.$1;
        e.release = h.$1;
        e.hitLeft = h.$2;
        e.steps = c.steps(until: c.takeOffBefore(h.$1) ?? h.$1);
        e.load = c.minKneeTime(before: h.$1);
        e.minKnee = c.minKnee(before: h.$1);
        e.elbow = c.elbowAt(c.frame(h.$1), left: h.$2);
        e.landing = c.landingAfter(h.$1);
        e.start = c.motionStart();
      case _Motion.overhead:
        final h = c.wristPeak();
        if (h == null) break;
        e.contact = h.$1;
        e.hitLeft = h.$2;
        e.toss = c.wristPeakTime(left: !h.$2, before: h.$1);
        e.minKnee = c.minKnee(before: h.$1);
        e.load = c.minKneeTime(before: h.$1);
        e.elbow = c.elbowAt(c.frame(h.$1), left: h.$2);
        e.start = c.motionStart();
      case _Motion.swing:
        final l = c.peakSpeed(J.lWrist), r = c.peakSpeed(J.rWrist);
        if (l == null && r == null) break;
        final left = r == null || (l != null && l.$2 >= r.$2);
        e.contact = (left ? l : r)!.$1;
        e.hitLeft = left;
        e.minKnee = c.minKnee(before: e.contact! + 0.3, from: e.contact! - 0.6);
        e.elbow = c.elbowAt(c.frame(e.contact!), left: left);
        e.start = c.motionStart();
    }
    return e;
  }
}

class _Events {
  _Events(this.duration);
  final double duration;
  double? start, plant, contact, release, load, toss, landing;
  bool? plantLeft, hitLeft;
  int? steps;
  double? elbow, minKnee;

  double? phaseTime(String id) {
    final key = contact ?? release;
    double? around(double? t, double d) => t == null ? null : (t + d).clamp(0.0, duration);
    return switch (id) {
      'approach' => start != null && key != null ? (start! + key) / 2 : around(key, -0.6),
      'plant' => plant ?? around(key, -0.12),
      'contact' => contact ?? release,
      'release' => release ?? contact,
      'follow' => around(key, 0.3),
      'stance' => start ?? around(load ?? key, -0.4),
      'load' => load ?? around(key, -0.3),
      'jump' => load != null && key != null ? (load! + key) / 2 : around(key, -0.15),
      'toss' => toss ?? around(key, -0.5),
      'trophy' => around(key, -0.25),
      'swing' => around(key, -0.12),
      'prep' => around(key, -0.5),
      'platform' => around(key, -0.1),
      'landing' => landing ?? around(key, 0.45),
      'head' => around(key, -0.05),
      _ => key,
    };
  }
}

/// Track helpers in normalised units (body heights per second for speeds).
class _Ctx {
  _Ctx(this.track) {
    final st = <double>[];
    final fl = <double>[];
    for (final f in track.frames) {
      final nose = f[J.nose];
      final a = [f[J.lAnkle], f[J.rAnkle]].whereType<Offset>();
      if (a.isEmpty) continue;
      final low = a.map((p) => p.dy).reduce(math.max);
      fl.add(low);
      if (nose != null) st.add((low - nose.dy) / 0.89); // nose sits ~89 % of stature above the ankles
    }
    stature = st.isEmpty ? null : _median(st);
    floorY = fl.isEmpty ? null : _median(fl);
  }

  final PoseTrack track;
  late final double? stature;
  late final double? floorY;

  List<PoseFrame> get frames => track.frames;
  double get dt => 1 / track.fps;

  PoseFrame? frame(double? t) => t == null ? null : track.at(t);

  static double _median(List<double> v) {
    final s = [...v]..sort();
    return s[s.length ~/ 2];
  }

  double? knee(PoseFrame f, {required bool left}) {
    final h = f[left ? J.lHip : J.rHip], k = f[left ? J.lKnee : J.rKnee], a = f[left ? J.lAnkle : J.rAnkle];
    if (h == null || k == null || a == null) return null;
    return angleAt(h, k, a);
  }

  double? elbowAt(PoseFrame? f, {required bool left}) {
    if (f == null) return null;
    final s = f[left ? J.lShoulder : J.rShoulder], e = f[left ? J.lElbow : J.rElbow], w = f[left ? J.lWrist : J.rWrist];
    if (s == null || e == null || w == null) return null;
    return angleAt(s, e, w);
  }

  /// (time, speed in statures/s) of a joint's fastest moment.
  (double, double)? peakSpeed(int joint) {
    final st = stature;
    if (st == null || st <= 0) return null;
    (double, double)? best;
    for (var i = 1; i < frames.length - 1; i++) {
      final a = frames[i - 1][joint], b = frames[i + 1][joint];
      if (a == null || b == null) continue;
      final v = (b - a).distance / (2 * dt) / st;
      if (best == null || v > best.$2) best = (frames[i].t, v);
    }
    return best;
  }

  /// Highest wrist (time, isLeft).
  (double, bool)? wristPeak() {
    (double, bool, double)? best;
    for (final f in frames) {
      for (final left in [true, false]) {
        final w = f[left ? J.lWrist : J.rWrist];
        if (w == null) continue;
        if (best == null || w.dy < best.$3) best = (f.t, left, w.dy);
      }
    }
    return best == null ? null : (best.$1, best.$2);
  }

  double? wristPeakTime({required bool left, required double before}) {
    double? t, y;
    for (final f in frames) {
      if (f.t >= before) break;
      final w = f[left ? J.lWrist : J.rWrist];
      if (w != null && (y == null || w.dy < y)) {
        y = w.dy;
        t = f.t;
      }
    }
    return t;
  }

  double? _kneeAvg(PoseFrame f) {
    final v = [knee(f, left: true), knee(f, left: false)].whereType<double>();
    return v.isEmpty ? null : v.reduce(math.min);
  }

  double? minKnee({required double before, double from = 0}) {
    double? m;
    for (final f in frames) {
      if (f.t < from || f.t > before) continue;
      final k = _kneeAvg(f);
      if (k != null && (m == null || k < m)) m = k;
    }
    return m;
  }

  double? minKneeTime({required double before}) {
    double? m, t;
    for (final f in frames) {
      if (f.t > before) break;
      final k = _kneeAvg(f);
      if (k != null && (m == null || k < m)) {
        m = k;
        t = f.t;
      }
    }
    return t;
  }

  /// Set point: the most bent elbow while the ball is up (wrist above the
  /// shoulder), strictly before release. Values under 30° are tracking noise.
  double? minElbow({required bool left, required double from, required double to}) {
    double? m;
    for (final f in frames) {
      if (f.t < from || f.t >= to - 1e-6) continue;
      final w = f[left ? J.lWrist : J.rWrist], sh = f[left ? J.lShoulder : J.rShoulder];
      if (w == null || sh == null || w.dy >= sh.dy) continue;
      final e = elbowAt(f, left: left);
      if (e != null && e >= 30 && (m == null || e < m)) m = e;
    }
    return m;
  }

  List<(double, double)> _hipSeries() => [
        for (final f in frames)
          if (f.mid(J.lHip, J.rHip) case final h?) (f.t, h.dy),
      ];

  double? _hipBaseline() {
    final s = _hipSeries();
    if (s.length < 4) return null;
    return _median([for (final p in s.take(math.max(3, s.length ~/ 5))) p.$2]);
  }

  /// How far the hips rose above their standing height (pixels).
  double? hipRise() {
    final s = _hipSeries();
    final base = _hipBaseline();
    if (base == null) return null;
    final top = s.map((p) => p.$2).reduce(math.min);
    final rise = base - top;
    return rise > 0 ? rise : 0;
  }

  double? hipPeakTime() {
    final s = _hipSeries();
    if (s.isEmpty) return null;
    return s.reduce((a, b) => b.$2 < a.$2 ? b : a).$1;
  }

  /// Last frame before [t] where the hips were still at standing height.
  double? takeOffBefore(double t) {
    final base = _hipBaseline();
    final st = stature;
    if (base == null || st == null) return null;
    double? last;
    for (final p in _hipSeries()) {
      if (p.$1 > t) break;
      if (p.$2 >= base - 0.03 * st) last = p.$1;
    }
    return last;
  }

  /// First frame after [t] where the hips are back to standing height.
  double? landingAfter(double? t) {
    final base = _hipBaseline();
    final st = stature;
    if (t == null || base == null || st == null) return null;
    for (final p in _hipSeries()) {
      if (p.$1 > t && p.$2 >= base - 0.03 * st) return p.$1;
    }
    return null;
  }

  /// When the body starts moving (hips travel > 2 % of stature from the start).
  double? motionStart() {
    final s = _hipSeries();
    final st = stature;
    if (s.isEmpty || st == null) return null;
    final first = s.first;
    for (final p in s) {
      if ((p.$2 - first.$2).abs() > 0.02 * st) return p.$1;
    }
    for (final f in frames) {
      final r = f.mid(J.lHip, J.rHip);
      final r0 = frames.first.mid(J.lHip, J.rHip);
      if (r != null && r0 != null && (r.dx - r0.dx).abs() > 0.02 * st) return f.t;
    }
    return null;
  }

  /// Steps = the feet passing each other (left/right ankle order flips) before [until].
  int? steps({required double until}) {
    final st = stature;
    if (st == null) return null;
    int? sign;
    var n = 0;
    var seen = false;
    for (final f in frames) {
      if (f.t > until) break;
      final l = f[J.lAnkle], r = f[J.rAnkle];
      if (l == null || r == null) continue;
      seen = true;
      final d = l.dx - r.dx;
      if (d.abs() < 0.04 * st) continue; // hysteresis: ignore feet side by side
      final s = d.sign.toInt();
      if (sign != null && s != sign) n++;
      sign = s;
    }
    return seen ? n : null;
  }
}
