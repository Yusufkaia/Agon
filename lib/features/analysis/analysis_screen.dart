import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/photo_tile.dart';
import '../../data/analysis_models.dart';
import '../../data/models.dart';
import '../../state/analysis_state.dart';
import '../../state/entitlements.dart';
import '../pro/paywall_sheet.dart';
import 'analysis_ui.dart';
import 'report_screen.dart';
import 'sport_moves_screen.dart';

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
                color: AppColors.textSecondary,
                text: l.analysisQuota(used.clamp(0, ent.analysesPerMonth), ent.analysesPerMonth),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(l.analysisSubtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption),
          const SizedBox(height: 18),
          Text(l.analysisChooseSport, style: AppText.section),
          const SizedBox(height: 10),
          PhotoGrid(
            aspectRatio: 0.92,
            children: [for (final sport in AnalysisCatalog.sports) _SportTile(sport: sport)],
          ),
          const SizedBox(height: 24),
          Text(l.analysisHistory, style: AppText.section),
          const SizedBox(height: 10),
          if (st.reports.isEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              decoration: analysisCardDecoration(),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.gold.withValues(alpha: 0.14),
                    ),
                    child: const Icon(Icons.videocam_outlined, color: AppColors.goldLight),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.analysisNoHistoryTitle, style: AppText.cardTitle.copyWith(fontSize: 16)),
                        const SizedBox(height: 2),
                        Text(l.analysisNoHistory, style: AppText.caption),
                      ],
                    ),
                  ),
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

/// A sport on its photo; opens the page with that sport's moves.
class _SportTile extends StatelessWidget {
  const _SportTile({required this.sport});
  final SportType sport;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final n = AnalysisCatalog.forSport(sport).length;
    return Semantics(
      button: true,
      label: sport.label(l),
      child: PhotoTile(
        imageId: AnalysisCatalog.sportPhoto(sport),
        fallback: [sport.color, AppColors.surface],
        onTap: () => Navigator.of(context).push(IosUi.page(SportMovesScreen(sport: sport))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(sport.label(l), style: AppText.cardTitle.copyWith(fontSize: 20, shadows: photoTextShadow)),
              ),
              Text(l.analysisMovesCount(n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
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
                  Text(skill?.title ?? report.skillId,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.cardTitle.copyWith(fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (skill != null) skill.sport.label(context.l10n),
                      DateFormat.yMMMd(Localizations.localeOf(context).toString()).format(d),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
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
