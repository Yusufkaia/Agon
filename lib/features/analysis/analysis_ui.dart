import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../data/analysis_models.dart';
import '../../core/firebase_bootstrap.dart';
import 'analysis_service.dart';
import 'firebase_analysis_service.dart';
import 'pose/pose_track.dart';

/// Swapped for the Firebase + Gemini implementation in phase A4.
/// Gemini through Firebase once the project is configured (docs/firebase-setup.md);
/// until then labelled on-device sample reports.
final analysisServiceProvider = Provider<AnalysisService>((_) => FirebaseBootstrap.ready
    ? const FirebaseAnalysisService(pose: VisionPoseSource())
    : const SampleAnalysisService(pose: VisionPoseSource()));

BoxDecoration analysisCardDecoration({Color? border}) => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: border ?? AppColors.stroke),
    );

Color scoreColor(int score) => score >= 75
    ? AppColors.success
    : score >= 50
        ? AppColors.goldLight
        : AppColors.warning;

Color verdictColor(PhaseVerdict v) => switch (v) {
      PhaseVerdict.good => AppColors.success,
      PhaseVerdict.improve => AppColors.goldLight,
      PhaseVerdict.miss => AppColors.warning,
    };

extension AnalysisLabels on BuildContext {
  String verdictLabel(PhaseVerdict v) => switch (v) {
        PhaseVerdict.good => l10n.analysisVerdictGood,
        PhaseVerdict.improve => l10n.analysisVerdictImprove,
        PhaseVerdict.miss => l10n.analysisVerdictMiss,
      };

  String levelLabel(AnalysisLevel v) => switch (v) {
        AnalysisLevel.beginner => l10n.analysisLevelBeginner,
        AnalysisLevel.intermediate => l10n.analysisLevelIntermediate,
        AnalysisLevel.advanced => l10n.analysisLevelAdvanced,
      };
}

String fmtNum(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

class AnalysisChip extends StatelessWidget {
  const AnalysisChip({super.key, required this.text, this.icon, this.color = AppColors.goldLight});
  final String text;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.stroke),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 15, color: color), const SizedBox(width: 4)],
            Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      );
}

class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.score});
  final int score;

  @override
  Widget build(BuildContext context) => Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scoreColor(score), width: 2.5),
        ),
        child: Text('$score', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: scoreColor(score))),
      );
}

/// 0–100 ring; the arc and number count up once (static under Reduce Motion).
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 132});
  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: score / 100),
      duration: Fx.reduced(context) ? Duration.zero : const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, scoreColor(score)),
          child: Center(
            child: RollingNumber(
              value: score,
              style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.w900, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.085;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = Colors.white.withValues(alpha: 0.08));
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color;
}

/// Your value against the target band.
class MetricBar extends StatelessWidget {
  const MetricBar({super.key, required this.spec, required this.value});
  final AnalysisMetricSpec spec;
  final double value;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final span = (spec.hi - spec.lo).abs();
    final min = spec.lo - span;
    final max = spec.hi + span;
    double pos(double x) => ((x - min) / (max - min)).clamp(0.0, 1.0);
    final inRange = value >= spec.lo && value <= spec.hi;
    final color = inRange ? AppColors.success : AppColors.warning;
    final unit = spec.unit.isEmpty ? '' : (spec.unit == '°' || spec.unit == '%' ? spec.unit : ' ${spec.unit}');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(spec.title, style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('${fmtNum(value)}$unit', style: TextStyle(fontWeight: FontWeight.w900, color: color)),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, c) => SizedBox(
            height: 14,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
                Positioned(
                  left: c.maxWidth * pos(spec.lo),
                  width: c.maxWidth * (pos(spec.hi) - pos(spec.lo)),
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
                Positioned(
                  left: (c.maxWidth * pos(value) - 7).clamp(0.0, c.maxWidth - 14),
                  top: 0,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: Colors.white, width: 2)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(l.analysisTarget(fmtNum(spec.lo), '${fmtNum(spec.hi)}$unit'), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }
}
