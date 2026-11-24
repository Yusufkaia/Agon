import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:video_player/video_player.dart';

import '../../core/fx/fx.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../data/analysis_models.dart';
import '../../state/analysis_state.dart';
import '../../state/entitlements.dart';
import '../pro/paywall_sheet.dart';
import 'analysis_ui.dart';
import 'analysis_videos.dart';
import 'pose/pose_track.dart';
import 'report_pdf.dart';
import 'skill_screen.dart';

/// The report. Free tier: score, hook, profile and the top fix; Pro: the
/// whole thing (Entitlements.analysisFullReport).
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.reportId, this.fresh = false});
  final String reportId;

  /// Just produced (vs opened from history).
  final bool fresh;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  VideoPlayerController? _video;
  PoseTrack? _pose;
  bool _skeleton = true;
  ScrollController? _scroll;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final r = _report;
    final path = AnalysisVideos.resolve(r?.videoPath);
    if (path != null) {
      _video = VideoPlayerController.file(File(path))
        ..initialize().then((_) {
          if (mounted) setState(() {});
        });
      PoseTrack.load(path).then((t) {
        if (mounted && t != null) setState(() => _pose = t);
      });
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  AnalysisReport? get _report => ref.read(analysisProvider).reports.where((r) => r.id == widget.reportId).firstOrNull;

  void _seek(double t) {
    final v = _video;
    if (v == null || !v.value.isInitialized) return;
    v.seekTo(Duration(milliseconds: (t * 1000).round()));
    v.pause();
    setState(() {});
    // Timestamps sit far below the player, which leads the list: scroll back up so
    // the jump is visible (the off-screen player is not built, so no ensureVisible).
    final list = _scroll;
    if (list != null && list.hasClients && list.offset > 0) {
      if (Fx.reduced(context)) {
        list.jumpTo(0);
      } else {
        list.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
      }
    }
  }

  Future<void> _delete(AnalysisReport r) async {
    final l = context.l10n;
    final ok = await IosUi.confirm(
      context,
      title: l.analysisDelete,
      message: l.analysisDeleteConfirm,
      confirmLabel: l.analysisDelete,
      cancelLabel: l.cancel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final path = AnalysisVideos.resolve(r.videoPath);
    if (path != null) {
      for (final f in [path, PoseTrack.sidecarPath(path)]) {
        try {
          await File(f).delete();
        } on FileSystemException {
          // already gone
        }
      }
    }
    ref.read(analysisProvider.notifier).delete(r.id);
    if (mounted) Navigator.of(context).pop();
  }

  /// Coach report → A4 PDF → iOS share sheet (Files, AirDrop, Mail, Print…).
  Future<void> _exportPdf(AnalysisReport r, {required bool full, Rect? origin}) async {
    if (_exporting) return;
    final l = context.l10n;
    setState(() => _exporting = true);
    try {
      final bytes = await ReportPdf.build(report: r, l: l, fonts: await ReportPdfFonts.load(), full: full);
      await Printing.sharePdf(bytes: bytes, filename: ReportPdf.fileName(r), bounds: origin);
    } on Object {
      if (mounted) await IosUi.alert(context, title: l.analysisPdfError, primaryLabel: l.ok);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  static Rect? _originOf(BuildContext context) {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    ref.watch(analysisProvider);
    final r = _report;
    final safe = MediaQuery.paddingOf(context);
    if (r == null) return const Scaffold(backgroundColor: AppColors.background);
    final skill = AnalysisCatalog.byId(r.skillId);
    final ent = ref.watch(entitlementsProvider);
    final full = ent.analysisFullReport;
    final prev = ref.read(analysisProvider.notifier).previousFor(r.skillId, before: r.id);
    final profile = skill?.profile(r.profileId);
    final fixes = full ? r.fixes : r.fixes.take(1).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: StatusBarScrim(
        child: ScrollScene(
          resolve: SceneResolvers.cycle(const [FigureSet.analysis, FigureSet.charts], every: 640),
          builder: (context, scroll) => ListView(
            controller: _scroll = scroll,
            padding: EdgeInsets.fromLTRB(16, safe.top + 6, 16, safe.bottom + 28),
            children: [
              AnalysisHeader(
                title: skill?.title ?? r.skillId,
                subtitle: skill == null ? null : '${skill.sport.emoji} ${skill.sport.label(l)}',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Builder(
                      builder: (b) => Semantics(
                        button: true,
                        label: l.analysisExportPdf,
                        child: GestureDetector(
                          onTap: () => _exportPdf(r, full: full, origin: _originOf(b)),
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.ios_share_rounded, color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: l.analysisDelete,
                      child: GestureDetector(
                        onTap: () => _delete(r),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.delete_outline_rounded, color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (r.sample) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: analysisCardDecoration(border: AppColors.warning.withValues(alpha: 0.6)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnalysisChip(text: l.analysisSampleBadge, color: AppColors.warning),
                      const SizedBox(width: 10),
                      Expanded(child: Text(l.analysisSampleNote, style: AppText.caption)),
                    ],
                  ),
                ),
              ],
              if (_video != null) ...[
                const SizedBox(height: 12),
                _VideoBox(controller: _video!, pose: _skeleton ? _pose : null, onChanged: () => setState(() {})),
                if (_pose != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _skeleton = !_skeleton),
                        child: AnalysisChip(
                          icon: _skeleton ? Icons.accessibility_new_rounded : Icons.visibility_off_outlined,
                          text: l.analysisSkeleton,
                          color: _skeleton ? AppColors.goldLight : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              // Score + level + confidence.
              Row(
                children: [
                  ScoreRing(score: r.score),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.levelLabel(r.level),
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: scoreColor(r.score)),
                        ),
                        const SizedBox(height: 6),
                        AnalysisChip(
                          text: l.analysisConfidence((r.confidence * 100).round()),
                          icon: Icons.verified_outlined,
                        ),
                        const SizedBox(height: 6),
                        if (!ent.analysisCompare)
                          const SizedBox.shrink()
                        else if (prev == null)
                          Text(l.analysisFirstAttempt, style: AppText.caption)
                        else
                          Text(
                            l.analysisSinceLast('${r.score - prev.score >= 0 ? '+' : ''}${r.score - prev.score}'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: r.score >= prev.score ? AppColors.success : AppColors.warning,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // The hook: the single most surprising finding (plan § 3b-4).
              Container(
                padding: const EdgeInsets.all(16),
                decoration: analysisCardDecoration(border: AppColors.gold.withValues(alpha: 0.6)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.format_quote_rounded, color: AppColors.goldLight, size: 28),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.hook,
                        style: AppText.body.copyWith(fontSize: 17, height: 1.35, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              if (profile != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: analysisCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.analysisProfile, style: AppText.caption),
                      const SizedBox(height: 4),
                      Text(profile.title, style: AppText.cardTitle.copyWith(fontSize: 20, color: AppColors.goldLight)),
                      const SizedBox(height: 4),
                      Text(profile.text, style: AppText.body),
                    ],
                  ),
                ),
              ],
              _title(l.analysisFixes),
              for (var i = 0; i < fixes.length; i++) ...[
                _FixCard(index: i + 1, fix: fixes[i], onSeek: _seek),
                const SizedBox(height: 10),
              ],
              if (full && r.observations.isNotEmpty) ...[
                _title(l.analysisNoticed),
                for (final o in r.observations) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: analysisCardDecoration(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.visibility_outlined, color: AppColors.goldLight, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(o.text, style: AppText.body)),
                        const SizedBox(width: 8),
                        _TimeChip(t: o.t, onSeek: _seek),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (full) ...[
                _title(l.analysisPhases),
                if (skill != null)
                  for (final p in r.phases)
                    if (skill.phase(p.phaseId) case final phase?) ...[
                      _PhaseRow(title: phase.title, weight: phase.weight, result: p, onSeek: _seek),
                      const SizedBox(height: 10),
                    ],
                if (skill != null && r.metrics.isNotEmpty) ...[
                  _title(l.analysisMetrics),
                  if (r.measured)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnalysisChip(
                          text: l.analysisMeasuredBadge,
                          icon: Icons.straighten_rounded,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: analysisCardDecoration(),
                    child: Column(
                      children: [
                        for (final e in r.metrics.entries)
                          if (skill.metric(e.key) case final spec?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: MetricBar(spec: spec, value: e.value),
                            ),
                      ],
                    ),
                  ),
                ],
              ] else ...[
                const SizedBox(height: 6),
                _LockedCard(onTap: () => PaywallSheet.show(context)),
              ],
              const SizedBox(height: 18),
              Builder(
                builder: (b) => SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _exporting ? null : () => _exportPdf(r, full: full, origin: _originOf(b)),
                    icon: _exporting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.picture_as_pdf_rounded),
                    label: Text(l.analysisExportPdf, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (skill != null)
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.surfaceHigh,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => Navigator.of(context).pushReplacement(IosUi.page(SkillScreen(skillId: skill.id))),
                    icon: const Icon(Icons.replay_rounded, color: AppColors.goldLight),
                    label: Text(l.analysisTryAgain, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              const SizedBox(height: 12),
              Text(l.analysisNotMedical, textAlign: TextAlign.center, style: AppText.caption),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
    child: Text(text, style: AppText.section),
  );
}

class _VideoBox extends StatelessWidget {
  const _VideoBox({required this.controller, required this.onChanged, this.pose});
  final VideoPlayerController controller;
  final VoidCallback onChanged;

  /// Skeleton drawn over the current frame (repaints only with the video).
  final PoseTrack? pose;

  @override
  Widget build(BuildContext context) {
    final v = controller.value;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: v.isInitialized && v.aspectRatio > 0 ? v.aspectRatio.clamp(0.56, 1.8) : 16 / 9,
        child: GestureDetector(
          onTap: () {
            v.isPlaying ? controller.pause() : controller.play();
            onChanged();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              if (v.isInitialized)
                FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: v.size.width,
                    height: v.size.height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        VideoPlayer(controller),
                        if (pose != null && pose!.width > 0)
                          ValueListenableBuilder<VideoPlayerValue>(
                            valueListenable: controller,
                            builder: (_, value, _) => CustomPaint(
                              painter: SkeletonPainter(
                                frame: pose!.at(value.position.inMilliseconds / 1000),
                                scale: v.size.width / pose!.width,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (!v.isPlaying)
                const Center(child: Icon(Icons.play_circle_fill_rounded, size: 56, color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({required this.t, required this.onSeek});
  final double t;
  final void Function(double) onSeek;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: () => onSeek(t),
      child: AnalysisChip(text: context.l10n.analysisAt(t.toStringAsFixed(1)), icon: Icons.play_arrow_rounded),
    ),
  );
}

class _FixCard extends StatelessWidget {
  const _FixCard({required this.index, required this.fix, required this.onSeek});
  final int index;
  final AnalysisFix fix;
  final void Function(double) onSeek;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: analysisCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: AppColors.gold,
              child: Text(
                '$index',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.black),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(fix.title, style: AppText.cardTitle.copyWith(fontSize: 17))),
            if (fix.t != null) _TimeChip(t: fix.t!, onSeek: onSeek),
          ],
        ),
        const SizedBox(height: 8),
        Text(fix.why, style: AppText.body),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.fitness_center_rounded, size: 18, color: AppColors.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${context.l10n.analysisDrill}: ',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(text: fix.drill),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PhaseRow extends StatelessWidget {
  const _PhaseRow({required this.title, required this.weight, required this.result, required this.onSeek});
  final String title;
  final double weight;
  final PhaseResult result;
  final void Function(double) onSeek;

  @override
  Widget build(BuildContext context) {
    final c = verdictColor(result.verdict);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: analysisCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$title · ${NumberFormat.percentPattern(Localizations.localeOf(context).toString()).format(weight)}',
                  style: AppText.cardTitle.copyWith(fontSize: 16),
                ),
              ),
              AnalysisChip(text: context.verdictLabel(result.verdict), color: c),
              const SizedBox(width: 6),
              _TimeChip(t: result.t, onSeek: onSeek),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: result.score / 100,
              minHeight: 6,
              color: c,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          const SizedBox(height: 8),
          Text(result.note, style: AppText.body),
        ],
      ),
    );
  }
}

class _LockedCard extends StatelessWidget {
  const _LockedCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: analysisCardDecoration(border: AppColors.proYellow.withValues(alpha: 0.6)),
        child: Row(
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppColors.proYellow, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.analysisLockedTitle, style: AppText.cardTitle.copyWith(fontSize: 17)),
                  const SizedBox(height: 2),
                  Text(l.analysisLockedBody, style: AppText.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.proYellow),
          ],
        ),
      ),
    );
  }
}

/// Bones and joints of one pose frame, scaled from pose pixels to video pixels.
class SkeletonPainter extends CustomPainter {
  SkeletonPainter({required this.frame, required this.scale});
  final PoseFrame? frame;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null || !f.hasPerson) return;
    final w = size.width / 120;
    final bone = Paint()
      ..color = AppColors.goldLight.withValues(alpha: 0.9)
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = Colors.white;
    for (final b in J.bones) {
      final a = f[b[0]], c = f[b[1]];
      if (a != null && c != null) canvas.drawLine(a * scale, c * scale, bone);
    }
    for (final p in f.joints) {
      if (p != null) canvas.drawCircle(p * scale, w * 1.1, dot);
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) => old.frame != frame || old.scale != scale;
}
