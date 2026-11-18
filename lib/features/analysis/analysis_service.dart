import 'dart:math' as math;

import '../../data/analysis_models.dart';
import '../../data/content.dart';
import 'pose/pose_metrics.dart';
import 'pose/pose_track.dart';

/// Order shown on the progress screen: measure on the phone, upload, server
/// check, AI coach.
enum AnalysisStep { pose, upload, check, coach }

class AnalysisRequest {
  const AnalysisRequest({
    required this.skill,
    required this.videoPath,
    required this.videoBytes,
    required this.durationSeconds,
    this.previous,
  });
  final AnalysisSkill skill;
  final String videoPath;
  final int videoBytes;
  final double durationSeconds;

  /// Last report for the same skill (progress memory, plan § 3b-8).
  final AnalysisReport? previous;
}

enum RejectReason { noPerson, crowded, notThisMove, unsafe, unclear }

/// The clip can't be analysed (never costs quota).
class AnalysisRejected implements Exception {
  const AnalysisRejected(this.reason);
  final RejectReason reason;

  /// Server reasons (server/agon_analysis/prompt.py REJECT_REASONS).
  static RejectReason fromServer(String? r) => switch (r) {
        'no_person' => RejectReason.noPerson,
        'several_people' => RejectReason.crowded,
        'not_this_move' => RejectReason.notThisMove,
        'unsafe' => RejectReason.unsafe,
        _ => RejectReason.unclear,
      };
}

/// The server's monthly counter is full (it is the source of truth).
class AnalysisQuotaExceeded implements Exception {
  const AnalysisQuotaExceeded();
}

/// The app talks only to this interface: [SampleAnalysisService] (offline,
/// labelled sample text) or FirebaseAnalysisService (Gemini, A4).
abstract class AnalysisService {
  Future<AnalysisReport> analyze(AnalysisRequest req, void Function(AnalysisStep) onStep);
}

/// On-device body pose shared by both services. Rejects empty/crowded clips and
/// saves the skeleton next to the video for the report overlay.
Future<PoseAnalysis?> measureOnDevice(AnalysisRequest req, PoseSource? pose) async {
  final track = await pose?.analyze(req.videoPath);
  if (track == null) return null;
  final measured = PoseMetrics.analyze(req.skill, track);
  if (measured.crowded) throw const AnalysisRejected(RejectReason.crowded);
  if (!measured.usable) throw const AnalysisRejected(RejectReason.noPerson);
  try {
    await track.save(req.videoPath);
  } on Object {
    // overlay is optional
  }
  return measured;
}

class SampleAnalysisService implements AnalysisService {
  const SampleAnalysisService({this.pose, this.stepDelay = const Duration(milliseconds: 700)});

  /// On-device body pose (A3). null = no measurements (tests).
  final PoseSource? pose;
  final Duration stepDelay;

  @override
  Future<AnalysisReport> analyze(AnalysisRequest req, void Function(AnalysisStep) onStep) async {
    onStep(AnalysisStep.pose);
    final measured = await measureOnDevice(req, pose);
    onStep(AnalysisStep.upload);
    await Future<void>.delayed(stepDelay);
    onStep(AnalysisStep.check);
    await Future<void>.delayed(stepDelay);
    onStep(AnalysisStep.coach);
    await Future<void>.delayed(stepDelay);
    return SampleReports.build(req, now: DateTime.now(), pose: measured);
  }
}

/// Deterministic sample reports: the same video (size + length) always gives
/// the same report, written for the skill's own phases and metrics.
abstract final class SampleReports {
  /// Which phase a metric is evidence for (first one the skill has).
  static const _metricPhases = <String, List<String>>{
    'plant_knee': ['plant'],
    'trunk_lean': ['contact', 'release'],
    'approach_steps': ['approach'],
    'elbow': ['release', 'contact', 'trophy'],
    'knee_bend': ['load', 'stance', 'prep', 'platform'],
    'jump_height': ['jump'],
    'contact_height': ['contact', 'toss'],
    'release_time': ['release'],
  };

  static AnalysisReport build(AnalysisRequest req, {required DateTime now, PoseAnalysis? pose}) {
    final skill = req.skill;
    final rnd = math.Random(Object.hash(skill.id, req.videoBytes, (req.durationSeconds * 10).round()));
    final lang = Content.language == 'tr' ? 'tr' : 'en';
    final dur = req.durationSeconds.clamp(1.0, 60.0);

    // Measured metrics decide their phase; the rest is sample text.
    final metrics = <String, double>{...?pose?.metrics};
    final measuredFor = <String, AnalysisMetricSpec>{};
    for (final m in skill.metrics) {
      if (!metrics.containsKey(m.id)) continue;
      final phase = _metricPhases[m.id]?.firstWhere((id) => skill.phase(id) != null, orElse: () => '');
      if (phase != null && phase.isNotEmpty) measuredFor.putIfAbsent(phase, () => m);
    }

    final phases = <PhaseResult>[];
    for (var i = 0; i < skill.phases.length; i++) {
      final p = skill.phases[i];
      var score = 45 + rnd.nextInt(48); // 45–92
      final spec = measuredFor[p.id];
      String? measuredText;
      if (spec != null) {
        final v = metrics[spec.id]!;
        final inRange = v >= spec.lo && v <= spec.hi;
        score = inRange ? math.max(score, 76) : math.min(score, 66 - (_deviation(spec, v) * 20).round().clamp(0, 20));
        measuredText = _measured(spec, v, lang);
      }
      final verdict = score >= 75
          ? PhaseVerdict.good
          : score >= 55
              ? PhaseVerdict.improve
              : PhaseVerdict.miss;
      final t = pose?.phaseTimes[p.id] ?? double.parse((dur * (i + 1) / (skill.phases.length + 1)).toStringAsFixed(1));
      final tpl = _phase[p.id] ?? _phase['contact']!;
      final note = (verdict == PhaseVerdict.good ? tpl.good : tpl.improve)[lang]!;
      phases.add(PhaseResult(
        phaseId: p.id,
        verdict: verdict,
        score: score,
        t: t,
        note: measuredText == null ? note : '$note $measuredText',
      ));
    }
    final total = phases.fold<double>(0, (sum, r) => sum + r.score * skill.phase(r.phaseId)!.weight).round();


    // Fixes for the weakest phases first.
    final ranked = [...phases]..sort((a, b) => a.score.compareTo(b.score));
    final fixes = [
      for (final r in ranked.where((r) => r.verdict != PhaseVerdict.good).take(3))
        AnalysisFix(
          title: (_phase[r.phaseId] ?? _phase['contact']!).fixTitle[lang]!,
          why: r.note,
          drill: (_phase[r.phaseId] ?? _phase['contact']!).drill[lang]!,
          t: r.t,
        ),
    ];
    // Hook: the measurement furthest from its target, else the weakest phase.
    AnalysisMetricSpec? worstSpec;
    for (final m in skill.metrics) {
      final v = metrics[m.id];
      if (v == null || (v >= m.lo && v <= m.hi)) continue;
      if (worstSpec == null || _deviation(m, v) > _deviation(worstSpec, metrics[worstSpec.id]!)) worstSpec = m;
    }
    final worst = worstSpec != null
        ? phases.firstWhere((p) => measuredFor[p.phaseId]?.id == worstSpec!.id, orElse: () => ranked.first)
        : ranked.first;
    final hook = '${skill.phase(worst.phaseId)!.title} (${worst.t} ${lang == 'tr' ? 'sn' : 's'}): ${worst.note}';

    return AnalysisReport(
      id: 'a${now.microsecondsSinceEpoch}',
      skillId: skill.id,
      createdAt: now,
      score: total.clamp(0, 100),
      level: AnalysisReport.levelFor(total),
      hook: hook,
      profileId: skill.profiles[rnd.nextInt(skill.profiles.length)].id,
      phases: phases,
      fixes: fixes,
      metrics: metrics,
      confidence: pose == null ? 0.6 + rnd.nextDouble() * 0.2 : (0.55 + pose.detectedRatio * 0.4).clamp(0, 0.95),
      sample: true,
      measured: pose != null && metrics.isNotEmpty,
      videoPath: req.videoPath,
    );
  }

  /// How far outside the target band, in band widths.
  static double _deviation(AnalysisMetricSpec m, double v) {
    final span = math.max((m.hi - m.lo).abs(), 1e-6);
    if (v < m.lo) return (m.lo - v) / span;
    if (v > m.hi) return (v - m.hi) / span;
    return 0;
  }

  static String _unit(AnalysisMetricSpec m, String lang) => switch (m.unit) {
        '°' || '%' => m.unit,
        '' => '',
        'sn' => lang == 'tr' ? ' sn' : ' s',
        final u => ' $u',
      };

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  static String _measured(AnalysisMetricSpec m, double v, String lang) {
    final u = _unit(m, lang);
    final est = m.id == 'jump_height' ? (lang == 'tr' ? ' (tahmini)' : ' (est.)') : '';
    return lang == 'tr'
        ? 'Ölçüm: ${m.title.toLowerCase()} ${_fmt(v)}$u$est, hedef ${_fmt(m.lo)}–${_fmt(m.hi)}$u.'
        : 'Measured: ${m.title.toLowerCase()} ${_fmt(v)}$u$est, target ${_fmt(m.lo)}–${_fmt(m.hi)}$u.';
  }

  static const _phase = <String, _PhaseText>{
    'approach': _PhaseText(
      good: {'tr': 'Son iki adımın kısalıyor ve ritmin hızlanıyor: topa dengeli geliyorsun.', 'en': 'Your last two steps shorten and speed up — you arrive balanced.'},
      improve: {'tr': 'Son adımın çok uzun; topa geldiğinde ağırlığın geride kalıyor.', 'en': 'Your final stride is too long; your weight is left behind at the ball.'},
      fixTitle: {'tr': 'Son adımı kısalt', 'en': 'Shorten the last stride'},
      drill: {'tr': 'Yere iki koni koy, son iki adımı aralarına sığdır: 3 set × 8 tekrar, sadece ritim.', 'en': 'Place two cones and fit your last two steps between them: 3 × 8 reps, rhythm only.'}),
    'plant': _PhaseText(
      good: {'tr': 'Destek ayağın topun yanına basıyor, parmak ucu hedefe dönük.', 'en': 'Your plant foot lands beside the ball, toes pointing at the target.'},
      improve: {'tr': 'Destek ayağın topun gerisinde kalıyor; gövden geriye yatıyor ve top yükseliyor.', 'en': 'Your plant foot lands behind the ball; your trunk leans back and the ball rises.'},
      fixTitle: {'tr': 'Destek ayağını topun yanına bas', 'en': 'Plant beside the ball'},
      drill: {'tr': 'Topun yanına bir işaret koy, 10 vuruşu yalnız o işarete basarak yap; vuruş gücünü yarıda tut.', 'en': 'Mark a spot beside the ball and hit 10 shots planting only there, at half power.'}),
    'contact': _PhaseText(
      good: {'tr': 'Temas anında bileğin kilitli ve topun hedeflediğin bölgesine vuruyorsun.', 'en': 'At contact your ankle/wrist is locked and you hit the part of the ball you aimed for.'},
      improve: {'tr': 'Temas anında başın kalkıyor: gözün topta değil hedefte, temas noktası kayıyor.', 'en': 'Your head lifts at contact — eyes on the target, not the ball — so the contact point drifts.'},
      fixTitle: {'tr': 'Temasta gözün topta kalsın', 'en': 'Eyes on the ball through contact'},
      drill: {'tr': 'Topun üstüne küçük bir nokta çiz; 10 tekrarda temas bitene kadar o noktaya bak.', 'en': 'Draw a dot on the ball; for 10 reps keep looking at it until contact is over.'}),
    'follow': _PhaseText(
      good: {'tr': 'Takip hareketin hedef çizgisinde bitiyor; enerji topa aktarılmış.', 'en': 'Your follow-through finishes on the target line — the energy went into the ball.'},
      improve: {'tr': 'Takip hareketin erken kesiliyor; vuruşun gücünün bir kısmı boşa gidiyor.', 'en': 'Your follow-through stops early, so part of the power is lost.'},
      fixTitle: {'tr': 'Hareketi sonuna kadar götür', 'en': 'Finish the motion'},
      drill: {'tr': 'Vuruştan sonra iki saniye son pozisyonda dur: 3 set × 6.', 'en': 'Hold the finish position for two seconds after each rep: 3 × 6.'}),
    'stance': _PhaseText(
      good: {'tr': 'Ayakların omuz genişliğinde, ağırlığın ayak önlerinde: hazır duruş.', 'en': 'Feet shoulder-width, weight on the balls of your feet — a ready stance.'},
      improve: {'tr': 'Ağırlığın topuklarda; ilk hareketin geç başlıyor.', 'en': 'Your weight sits on your heels, so your first move starts late.'},
      fixTitle: {'tr': 'Ağırlığı ayak önüne al', 'en': 'Shift weight to the forefoot'},
      drill: {'tr': 'Duruşta topuklarının altına kâğıt koy; kâğıt çekilince fark etmemelisin. 5 × 20 sn.', 'en': 'Put paper under your heels in stance; you shouldn\'t feel it pulled out. 5 × 20 s.'}),
    'load': _PhaseText(
      good: {'tr': 'Dizlerini bükerek gücü aşağıdan topluyorsun.', 'en': 'You bend your knees and load power from the ground.'},
      improve: {'tr': 'Diz bükümün az; güç dizden değil koldan geliyor.', 'en': 'Too little knee bend — the power comes from your arm, not your legs.'},
      fixTitle: {'tr': 'Gücü bacaktan al', 'en': 'Power from the legs'},
      drill: {'tr': 'Duvara 1 metre mesafeden yalnız bacakla 15 atış; kol sadece yönlendirir.', 'en': '15 shots from 1 m to a wall using only leg drive; the arm only guides.'}),
    'release': _PhaseText(
      good: {'tr': 'Bırakışta dirseğin topun altında, bileğin kuğu boynu gibi kapanıyor.', 'en': 'At release your elbow is under the ball and your wrist snaps like a swan neck.'},
      improve: {'tr': 'Dirseğin dışa açılıyor; top çembere yandan geliyor.', 'en': 'Your elbow flares out, so the ball approaches the rim from the side.'},
      fixTitle: {'tr': 'Dirseği topun altına al', 'en': 'Elbow under the ball'},
      drill: {'tr': 'Tek elle, çemberin 1 metre önünden 20 atış; dirsek hep göz hizasında hedefe baksın.', 'en': '20 one-hand shots from 1 m; elbow pointing at the target at eye level.'}),
    'jump': _PhaseText(
      good: {'tr': 'Sıçrayışın dikey; havada dengen bozulmuyor.', 'en': 'Your jump is vertical and you stay balanced in the air.'},
      improve: {'tr': 'Sıçrayışta öne kayıyorsun; vuruş/atış noktası her seferinde değişir.', 'en': 'You drift forward on the jump, so your release point changes every time.'},
      fixTitle: {'tr': 'Yukarı sıçra, öne değil', 'en': 'Jump up, not forward'},
      drill: {'tr': 'Bir çizginin üstünden sıçra ve aynı çizgiye in: 3 set × 8.', 'en': 'Jump from a line and land back on it: 3 × 8.'}),
    'toss': _PhaseText(
      good: {'tr': 'Top atışın tutarlı, vuruş omzunun hafif önünde.', 'en': 'Your toss is consistent, slightly in front of the hitting shoulder.'},
      improve: {'tr': 'Top atışın başının arkasına düşüyor; gövden geriye bükülmek zorunda kalıyor.', 'en': 'Your toss drifts behind your head, forcing your back to arch.'},
      fixTitle: {'tr': 'Topu öne at', 'en': 'Toss it in front'},
      drill: {'tr': 'Raketi/eli yere koy, 10 top at; top düşünce rakete/ele değmeli.', 'en': 'Put the racket/hand on the ground and toss 10 balls; they should land on it.'}),
    'trophy': _PhaseText(
      good: {'tr': 'Kupa pozisyonunda vuruş dirseğin omuz hizasında: güç depolanmış.', 'en': 'In the trophy position your hitting elbow is at shoulder height — power stored.'},
      improve: {'tr': 'Kupa pozisyonunda dirseğin omzun altında; rakete yeterli hız veremiyorsun.', 'en': 'Your elbow is below the shoulder in the trophy position, limiting racket speed.'},
      fixTitle: {'tr': 'Dirseği omuz hizasına kaldır', 'en': 'Elbow up to shoulder height'},
      drill: {'tr': 'Aynada kupa pozisyonunda 5 sn bekle, 10 tekrar; sonra yavaş servis.', 'en': 'Hold the trophy position for 5 s in a mirror, 10 reps; then slow serves.'}),
    'swing': _PhaseText(
      good: {'tr': 'Vuruş yayın aşağıdan yukarı; topa dönme veriyorsun.', 'en': 'Your swing path goes low to high — you\'re adding spin.'},
      improve: {'tr': 'Vuruşun yalnız koldan; kalça ve gövde dönüşü geç geliyor.', 'en': 'You swing with the arm only; hip and trunk rotation come late.'},
      fixTitle: {'tr': 'Kalçayla başlat', 'en': 'Start with the hips'},
      drill: {'tr': 'Raketsiz, kalçayı önce döndürerek 20 gölge vuruş.', 'en': '20 shadow swings without a racket, turning the hips first.'}),
    'prep': _PhaseText(
      good: {'tr': 'Hazırlığın erken; top sana gelmeden pozisyondasın.', 'en': 'Early preparation — you\'re set before the ball arrives.'},
      improve: {'tr': 'Hazırlığın geç; vuruşu aceleyle yapıyorsun.', 'en': 'Late preparation — you rush the shot.'},
      fixTitle: {'tr': 'Erken hazırlan', 'en': 'Prepare early'},
      drill: {'tr': 'Top fileyi geçerken "hazır" de ve raketi/elleri hazırla: 3 × 10.', 'en': 'Say "ready" as the ball crosses the net and set up: 3 × 10.'}),
    'platform': _PhaseText(
      good: {'tr': 'Kolların düz ve birleşik; platformun sabit.', 'en': 'Arms straight and together — a stable platform.'},
      improve: {'tr': 'Temasta kolların bükülüyor; top kontrolsüz yöne gidiyor.', 'en': 'Your arms bend at contact, sending the ball off line.'},
      fixTitle: {'tr': 'Kolları kilitle', 'en': 'Lock the arms'},
      drill: {'tr': 'Duvara 2 metreden 30 manşet; kollar hiç bükülmesin.', 'en': '30 passes against a wall from 2 m without bending the arms.'}),
    'landing': _PhaseText(
      good: {'tr': 'İki ayakla, dizler bükülü yumuşak iniyorsun.', 'en': 'Soft two-foot landing with bent knees.'},
      improve: {'tr': 'Tek ayak ve düz dizle iniyorsun; hem denge hem diz yükü açısından riskli.', 'en': 'You land on one foot with a straight knee — bad for balance and knee load.'},
      fixTitle: {'tr': 'Yumuşak iniş', 'en': 'Soft landing'},
      drill: {'tr': 'Basamaktan inip iki ayakla, dizler bükülü dur: 3 × 8.', 'en': 'Step off a box and stick a two-foot, bent-knee landing: 3 × 8.'}),
    'head': _PhaseText(
      good: {'tr': 'Başın sabit ve gözün son ana kadar topta.', 'en': 'Your head is still and your eyes stay on the ball to the end.'},
      improve: {'tr': 'Son adımda başın hedefe dönüyor; vuruşu kalecinin göreceği kadar erken ele veriyorsun.', 'en': 'Your head turns to the target on the last step — you show your intention early.'},
      fixTitle: {'tr': 'Bakışını son ana sakla', 'en': 'Hide your intention'},
      drill: {'tr': 'Hedefi vuruştan önce bir kez seç, sonra 10 vuruşta yalnız topa bak.', 'en': 'Pick the target once before the run-up, then watch only the ball for 10 reps.'}),
  };
}

class _PhaseText {
  const _PhaseText({required this.good, required this.improve, required this.fixTitle, required this.drill});
  final Map<String, String> good;
  final Map<String, String> improve;
  final Map<String, String> fixTitle;
  final Map<String, String> drill;
}
