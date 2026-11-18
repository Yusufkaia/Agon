import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/credited_photo.dart';
import '../../core/widgets/spring_button.dart';
import '../../data/image_credits.dart';
import '../../data/models.dart';
import '../../state/entitlements.dart';
import '../pro/paywall_sheet.dart';
import 'highlighted_text.dart';
import 'story_card.dart';

/// Detailed story reader (D1): parallax cover, colored highlights, 2–3
/// gallery photos between paragraphs. Pops with `true` → go to questions.
class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({super.key, required this.stage, required this.chapter});

  final StoryStage stage;
  final Chapter chapter;

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final stage = widget.stage;
    final chapter = widget.chapter;
    final ent = ref.watch(entitlementsProvider);
    final cover = ImageCredits.byId(stage.coverId);
    final gallery = stage.galleryIds.map(ImageCredits.byId).whereType<ImageCredit>().toList();
    final nameColor = chapter.color.computeLuminance() < 0.12 ? AppColors.gold : chapter.color;
    final sport = chapter.sports.first;

    // Paragraphs with gallery photos woven in after the 1st and 2nd paragraph;
    // leftovers go after the text.
    final body = <Widget>[];
    var g = 0;
    for (var i = 0; i < stage.paragraphs.length; i++) {
      body.add(Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: HighlightedText(stage.paragraphs[i], nameColor: nameColor),
      ));
      if (i < 2 && g < gallery.length) {
        body.add(Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: CreditedPhoto(credit: gallery[g++], height: 220),
        ));
      }
    }
    while (g < gallery.length) {
      body.add(Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: CreditedPhoto(credit: gallery[g++], height: 220),
      ));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SceneBackground(
        controller: _scroll,
        resolve: SceneResolvers.fixed(FigureSet.forSport(sport), tint: chapter.color),
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    stretch: true,
                    expandedHeight: 320,
                    backgroundColor: const Color(0xF0111114),
                    leading: Padding(
                      padding: const EdgeInsets.all(8),
                      child: SpringButton(
                        onTap: () => Navigator.pop(context),
                        child: const CircleAvatar(
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, color: Colors.white, size: 20),
                        ),
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      collapseMode: CollapseMode.parallax,
                      stretchModes: const [StretchMode.zoomBackground],
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          Hero(
                            tag: 'story-cover-${stage.id}',
                            child: cover != null
                                ? CreditedPhoto(credit: cover, borderRadius: 0)
                                : StoryCover(credit: null, chapter: chapter),
                          ),
                          const IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Color(0xCC0B0B0D)],
                                  stops: [0.55, 1],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                    sliver: SliverList.list(
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(l.stageLabel(stage.number, stage.year),
                                style: TextStyle(
                                    color: nameColor,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2)),
                            Text('${sport.emoji} ${sport.label(l)}',
                                style: const TextStyle(color: AppColors.textSecondary)),
                            if (stage.isPlaceholder)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.warning.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(l.draftContent,
                                    style: const TextStyle(
                                        color: AppColors.warning,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(stage.title,
                            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1)),
                        const SizedBox(height: 20),
                        ...body,
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.proYellow,
                            foregroundColor: Colors.black,
                            textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.quiz_rounded),
                          label: Text(l.toQuestions),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Pro: audio narration / deep analysis.
                    SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.goldLight,
                          side: const BorderSide(color: AppColors.gold),
                        ),
                        onPressed: () {
                          if (ent.storyAnalysis) {
                            AppToast.show(
                              context,
                              l.comingSoonAudio,
                              icon: Icons.headphones_rounded,
                              color: AppColors.goldLight,
                            );
                          } else {
                            PaywallSheet.show(context);
                          }
                        },
                        icon: Icon(ent.storyAnalysis ? Icons.headphones : Icons.lock_rounded, size: 18),
                        label: Text(l.listenAnalysis, style: const TextStyle(fontSize: 12, height: 1.15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
