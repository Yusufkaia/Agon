import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/haptics.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/photo_tile.dart';
import '../../core/widgets/layout.dart';
import '../../data/analysis_models.dart';
import '../../state/analysis_state.dart';
import '../../state/entitlements.dart';
import '../pro/paywall_sheet.dart';
import 'analysis_service.dart';
import 'analysis_ui.dart';
import 'pose/pose_track.dart';
import 'report_screen.dart';

/// One move: how to film it, what is scored, record / pick a video.
class SkillScreen extends ConsumerStatefulWidget {
  const SkillScreen({super.key, required this.skillId});
  final String skillId;

  @override
  ConsumerState<SkillScreen> createState() => _SkillScreenState();
}

class _SkillScreenState extends ConsumerState<SkillScreen> {
  bool _busy = false;

  Future<void> _start(ImageSource source) async {
    if (_busy) return;
    final skill = AnalysisCatalog.byId(widget.skillId);
    if (skill == null) return;
    final l = context.l10n;
    final ent = ref.read(entitlementsProvider);
    final ctrl = ref.read(analysisProvider.notifier);

    // 1. Monthly quota (free: 1, Pro: 30 — Entitlements).
    if (ctrl.remaining(ent) <= 0) {
      final i = await IosUi.alert(
        context,
        title: l.analysisQuotaTitle,
        message: ent.isPro
            ? l.analysisQuotaProBody(ent.analysesPerMonth)
            : l.analysisQuotaBody(
                const Entitlements(isPro: false).analysesPerMonth,
                const Entitlements(isPro: true).analysesPerMonth,
              ),
        primaryLabel: ent.isPro ? l.close : l.analysisSeePro,
        secondaryLabel: ent.isPro ? null : l.close,
      );
      if (i == 0 && !ent.isPro && mounted) await PaywallSheet.show(context);
      return;
    }

    // 2. One-time consent: the video goes to a third-party AI (App Review 5.1.2).
    if (!ref.read(analysisProvider).consented) {
      final ok = await IosUi.confirm(
        context,
        title: l.analysisConsentTitle,
        message: l.analysisConsentBody,
        confirmLabel: l.analysisConsentAccept,
        cancelLabel: l.cancel,
      );
      if (!ok) return;
      ctrl.giveConsent();
    }

    setState(() => _busy = true);
    try {
      // 3. Video.
      final picked = await ImagePicker().pickVideo(
        source: source,
        maxDuration: Duration(seconds: skill.maxSeconds),
        preferredCameraDevice: CameraDevice.rear,
      );
      if (picked == null || !mounted) return;

      // 4. Length check (the picker can't limit library videos).
      final probe = VideoPlayerController.file(File(picked.path));
      double seconds;
      try {
        await probe.initialize();
        seconds = probe.value.duration.inMilliseconds / 1000;
      } catch (_) {
        if (mounted) AppToast.show(context, l.analysisVideoError, isError: true);
        return;
      } finally {
        await probe.dispose();
      }
      if (!mounted) return;
      if (seconds > skill.maxSeconds + 0.5) {
        AppToast.show(context, l.analysisTooLong(skill.maxSeconds), isError: true);
        return;
      }
      if (seconds < skill.minSeconds) {
        AppToast.show(context, l.analysisTooShort(skill.minSeconds), isError: true);
        return;
      }

      // 5. Keep a private copy for replay (the picker's file is temporary).
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/analysis');
      await dir.create(recursive: true);
      final ext = picked.path.contains('.') ? picked.path.substring(picked.path.lastIndexOf('.')) : '.mov';
      final copy = await File(picked.path).copy('${dir.path}/${DateTime.now().microsecondsSinceEpoch}$ext');
      if (!mounted) return;

      final req = AnalysisRequest(
        skill: skill,
        videoPath: copy.path,
        videoBytes: await copy.length(),
        durationSeconds: seconds,
        previous: ref.read(analysisProvider.notifier).previousFor(skill.id),
      );
      if (!mounted) return;
      await Navigator.of(context).push(IosUi.page(AnalyzingScreen(request: req), fullscreen: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final skill = AnalysisCatalog.byId(widget.skillId);
    final ent = ref.watch(entitlementsProvider);
    ref.watch(analysisProvider);
    final left = ref.read(analysisProvider.notifier).remaining(ent);
    final safe = MediaQuery.paddingOf(context);
    if (skill == null) return const Scaffold(backgroundColor: AppColors.background);

    final locale = Localizations.localeOf(context).toString();
    final pct = NumberFormat.percentPattern(locale); // "%20" in Turkish, "20%" in English
    // Plain background: this page is text-heavy, so no figures behind the title.
    return Scaffold(
      backgroundColor: AppColors.background,
      body: StatusBarScrim(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, safe.top + 6, 16, 16),
                children: [
                  AnalysisHeader(title: skill.title, subtitle: skill.sport.label(l)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: PhotoTile(
                      imageId: skill.imageId,
                      alignment: skill.imageFocus,
                      fallback: [skill.sport.color, AppColors.surface],
                      scrim: 0.35,
                      child: const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Card(
                    icon: Icons.videocam_outlined,
                    title: l.analysisGuideTitle,
                    trailing: AnalysisChip(
                      text: l.analysisLength(skill.minSeconds, skill.maxSeconds),
                      icon: Icons.timer_outlined,
                      color: AppColors.textSecondary,
                    ),
                    children: [
                      for (var i = 0; i < skill.guide.length; i++)
                        Padding(
                          padding: EdgeInsets.only(bottom: i == skill.guide.length - 1 ? 0 : 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                margin: const EdgeInsets.only(top: 1),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.gold.withValues(alpha: 0.18),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.goldLight,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(skill.guide[i], style: AppText.body.copyWith(fontSize: 15))),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    icon: Icons.accessibility_new_rounded,
                    title: l.analysisPhasesTitle,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in skill.phases)
                            AnalysisChip(text: '${p.title} · ${pct.format(p.weight)}', color: AppColors.textPrimary),
                          for (final m in skill.metrics) AnalysisChip(text: m.title, icon: Icons.straighten_rounded),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(l.analysisNotMedical, textAlign: TextAlign.center, style: AppText.caption),
                ],
              ),
            ),
            // Always in reach: record / pick never fall below the fold.
            Container(
              padding: EdgeInsets.fromLTRB(16, 10, 16, safe.bottom + 10),
              decoration: const BoxDecoration(
                color: AppColors.background,
                border: Border(top: BorderSide(color: AppColors.stroke, width: 0.6)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.analysisQuota(ent.analysesPerMonth - left, ent.analysesPerMonth),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _BigButton(
                          icon: Icons.fiber_manual_record_rounded,
                          label: l.analysisRecord,
                          filled: true,
                          busy: _busy,
                          onTap: () => _start(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BigButton(
                          icon: Icons.video_library_outlined,
                          label: l.analysisPick,
                          busy: _busy,
                          onTap: () => _start(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back button + title row used by the analysis pages.
class AnalysisHeader extends StatelessWidget {
  const AnalysisHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Semantics(
        button: true,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(0, 8, 12, 8),
            child: Icon(Icons.arrow_back_ios_new_rounded, size: 22, color: AppColors.goldLight),
          ),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.largeTitle.copyWith(fontSize: 28)),
            if (subtitle != null) Text(subtitle!, style: AppText.caption),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.title, required this.children, this.trailing});
  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
    decoration: analysisCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.goldLight, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: AppText.cardTitle.copyWith(fontSize: 16))),
            ?trailing,
          ],
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.busy = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final bool busy;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: filled ? AppColors.proYellow : AppColors.surfaceHigh,
        foregroundColor: filled ? Colors.black : AppColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      onPressed: busy
          ? null
          : () {
              Haptics.light();
              onTap();
            },
      icon: Icon(icon, color: filled ? AppColors.danger : AppColors.goldLight),
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
    ),
  );
}

/// Runs the analysis with step-by-step progress, then shows the report.
/// A failed analysis never costs quota.
class AnalyzingScreen extends ConsumerStatefulWidget {
  const AnalyzingScreen({super.key, required this.request});
  final AnalysisRequest request;

  @override
  ConsumerState<AnalyzingScreen> createState() => _AnalyzingScreenState();
}

class _AnalyzingScreenState extends ConsumerState<AnalyzingScreen> {
  AnalysisStep _step = AnalysisStep.upload;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final service = ref.read(analysisServiceProvider);
    try {
      final report = await service.analyze(widget.request, (s) {
        if (mounted) setState(() => _step = s);
      });
      if (!mounted) return;
      ref.read(analysisProvider.notifier).addReport(report);
      Haptics.medium();
      await Navigator.of(context).pushReplacement(IosUi.page(ReportScreen(reportId: report.id, fresh: true)));
    } catch (e) {
      // Nothing is kept from a clip that couldn't be analysed.
      for (final path in [widget.request.videoPath, PoseTrack.sidecarPath(widget.request.videoPath)]) {
        try {
          await File(path).delete();
        } on FileSystemException {
          // not there
        }
      }
      if (!mounted) return;
      final l = context.l10n;
      final msg = switch (e) {
        AnalysisRejected(reason: RejectReason.noPerson) => l.analysisRejectNoPerson,
        AnalysisRejected(reason: RejectReason.crowded) => l.analysisRejectCrowded,
        AnalysisRejected(reason: RejectReason.notThisMove) => l.analysisRejectNotThisMove(widget.request.skill.title),
        AnalysisRejected(reason: RejectReason.unsafe) => l.analysisRejectUnsafe,
        AnalysisRejected(reason: RejectReason.unclear) => l.analysisRejectUnclear,
        AnalysisQuotaExceeded() => l.analysisQuotaTitle,
        _ => l.analysisFailed,
      };
      AppToast.show(context, msg, isError: true, duration: const Duration(seconds: 5));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = {
      AnalysisStep.upload: l.analysisStepUpload,
      AnalysisStep.check: l.analysisStepCheck,
      AnalysisStep.pose: l.analysisStepPose,
      AnalysisStep.coach: l.analysisStepCoach,
    };
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SceneBackground(
          resolve: SceneResolvers.fixed(FigureSet.analysis),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.request.skill.title, style: AppText.largeTitle.copyWith(fontSize: 28)),
                  const SizedBox(height: 24),
                  for (final s in AnalysisStep.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 26,
                            height: 26,
                            child: s.index < _step.index
                                ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
                                : s == _step
                                ? const Padding(
                                    padding: EdgeInsets.all(3),
                                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.goldLight),
                                  )
                                : const Icon(Icons.radio_button_unchecked, color: AppColors.textMuted),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              labels[s]!,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: s == _step ? FontWeight.w800 : FontWeight.w500,
                                color: s.index > _step.index ? AppColors.textMuted : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
