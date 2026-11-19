import 'package:material_ui/material_ui.dart';

import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/photo_tile.dart';
import '../../data/analysis_models.dart';
import '../../data/models.dart';
import 'skill_screen.dart';

/// Second step of AI Analiz: the moves of one sport, each on its own photo.
class SportMovesScreen extends StatelessWidget {
  const SportMovesScreen({super.key, required this.sport});
  final SportType sport;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final skills = AnalysisCatalog.forSport(sport);
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, safe.top + 6, 16, safe.bottom + 24),
        children: [
          AnalysisHeader(title: sport.label(l), subtitle: l.analysisChooseMove),
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: PhotoTile(
              imageId: AnalysisCatalog.sportPhoto(sport),
              fallback: [sport.color, AppColors.surface],
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    l.analysisSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700, shadows: photoTextShadow),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          PhotoGrid(
            aspectRatio: 0.82,
            children: [
              for (final s in skills)
                Semantics(
                  button: true,
                  label: s.title,
                  child: PhotoTile(
                    imageId: s.imageId,
                    alignment: s.imageFocus,
                    fallback: [sport.color, AppColors.surface],
                    onTap: () => Navigator.of(context).push(IosUi.page(SkillScreen(skillId: s.id))),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            s.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.cardTitle.copyWith(fontSize: 18, height: 1.1, shadows: photoTextShadow),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.timer_outlined, size: 13, color: Colors.white70),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  l.analysisLength(s.minSeconds, s.maxSeconds),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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
