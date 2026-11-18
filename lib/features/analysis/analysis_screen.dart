import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../data/analysis_models.dart';
import '../../data/models.dart';
import '../../state/analysis_state.dart';
import '../../state/entitlements.dart';
import '../pro/paywall_sheet.dart';
import 'analysis_ui.dart';
import 'report_screen.dart';
import 'skill_screen.dart';

/// AI Analiz tab: sport → move, plus past reports.
class AnalysisScreen extends ConsumerWidget {
  const AnalysisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final pad = Chrome.contentPadding(context);
    final ent = ref.watch(entitlementsProvider);
    final st = ref.watch(analysisProvider);
    final used = (st.month == AnalysisController.monthKey(AnalysisController.clock())) ? st.usedThisMonth : 0;
    final limit = ent.analysisHistoryLimit;
    final visible = limit == null ? st.reports : st.reports.take(limit).toList();
    final hidden = st.reports.length - visible.length;

    return ScrollScene(
      // Cameras & body pose → charts → film frames as you scroll (D2).
      resolve: SceneResolvers.cycle(const [FigureSet.analysis, FigureSet.charts, FigureSet.media], every: 520),
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(16, pad.top, 16, pad.bottom),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.tabAnalysis, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
              ),
              AnalysisChip(
                icon: Icons.bolt_rounded,
                text: l.analysisQuota(used.clamp(0, ent.analysesPerMonth), ent.analysesPerMonth),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(l.analysisSubtitle, style: AppText.caption),
          const SizedBox(height: 18),
          Text(l.analysisChoose, style: AppText.section),
          const SizedBox(height: 10),
          for (final sport in AnalysisCatalog.sports) ...[
            _SportCard(sport: sport),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          Text(l.analysisHistory, style: AppText.section),
          const SizedBox(height: 10),
          if (st.reports.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: analysisCardDecoration(),
              child: Row(
                children: [
                  const Icon(Icons.videocam_outlined, color: AppColors.goldLight),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l.analysisNoHistory, style: AppText.body)),
                ],
              ),
            )
          else ...[
            for (final r in visible) ...[
              _HistoryRow(report: r),
              const SizedBox(height: 8),
            ],
            if (hidden > 0)
              GestureDetector(
                onTap: () => PaywallSheet.show(context),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: analysisCardDecoration(),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_outline_rounded, color: AppColors.proYellow, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${l.analysisHistoryLocked} (+$hidden)', style: AppText.body)),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SportCard extends StatelessWidget {
  const _SportCard({required this.sport});
  final SportType sport;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final skills = AnalysisCatalog.forSport(sport);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.stroke),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [sport.color.withValues(alpha: 0.32), AppColors.surface],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(sport.icon, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(sport.label(l), style: AppText.cardTitle),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in skills)
                Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(IosUi.page(SkillScreen(skillId: s.id))),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.report});
  final AnalysisReport report;

  @override
  Widget build(BuildContext context) {
    final skill = AnalysisCatalog.byId(report.skillId);
    final d = report.createdAt;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(IosUi.page(ReportScreen(reportId: report.id))),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: analysisCardDecoration(),
        child: Row(
          children: [
            ScoreBadge(score: report.score),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${skill?.sport.emoji ?? ''} ${skill?.title ?? report.skillId}',
                      style: AppText.cardTitle.copyWith(fontSize: 16)),
                  Text('${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}',
                      style: AppText.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
