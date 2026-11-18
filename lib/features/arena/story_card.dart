import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/agon_image.dart';
import '../../core/widgets/spring_button.dart';
import '../../data/image_credits.dart';
import '../../data/models.dart';
import '../../state/entitlements.dart';
import '../../state/player_state.dart';
import '../pro/paywall_sheet.dart';
import 'story_screen.dart';

/// Story teaser card (D1): cover, short summary, branch progress and two
/// choices — continue to the questions, or read the detailed story
/// (1 🔑 on the free tier, free on Pro / if already read).
class StoryCard extends ConsumerWidget {
  const StoryCard({super.key, required this.stage, required this.chapter});

  final StoryStage stage;
  final Chapter chapter;

  static Future<void> open(BuildContext context, StoryStage stage, Chapter chapter) =>
      Navigator.of(context).push(IosUi.zoom(StoryCard(stage: stage, chapter: chapter)));

  Future<void> _read(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final player = ref.read(playerProvider);
    final free = ref.read(entitlementsProvider).freeDetailedReads ||
        player.readStages.contains(stage.id);
    final ctrl = ref.read(playerProvider.notifier);

    if (!free) {
      if (player.keys < 1) {
        final choice = await IosUi.alert(
          context,
          title: l.noKeysTitle,
          message: l.noKeysMessage,
          primaryLabel: l.ok,
          secondaryLabel: l.goPro,
        );
        if (choice == 1 && context.mounted) PaywallSheet.show(context);
        return;
      }
      final ok = await IosUi.confirm(
        context,
        title: l.readConfirmTitle,
        message: l.readConfirmMessage(player.keys),
        confirmLabel: l.unlock,
      );
      if (!ok || !context.mounted) return;
    }
    if (!ctrl.unlockDetailedRead(stage.id, free: free)) return;
    if (!context.mounted) return;
    final toQuestions = await Navigator.of(context).push<bool>(
      IosUi.page(StoryScreen(stage: stage, chapter: chapter), fullscreen: true),
    );
    if (toQuestions == true && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final player = ref.watch(playerProvider);
    final ent = ref.watch(entitlementsProvider);
    final cover = ImageCredits.byId(stage.coverId);
    final alreadyRead = player.readStages.contains(stage.id);
    final freeRead = ent.freeDetailedReads || alreadyRead;
    final total = stage.branchQuestions.length;
    final answered = List.generate(total, stage.branchId)
        .where(player.branchAnswers.containsKey)
        .length;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 440, maxHeight: MediaQuery.sizeOf(context).height * 0.86),
          child: Material(
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: chapter.color.withValues(alpha: 0.7), width: 1.4),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 10,
                        child: Hero(
                          tag: 'story-cover-${stage.id}',
                          child: StoryCover(credit: cover, chapter: chapter),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: SpringButton(
                          onTap: () => Navigator.pop(context),
                          child: const CircleAvatar(
                            radius: 17,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close, size: 18, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.stageLabel(stage.number, stage.year),
                            style: TextStyle(
                                color: chapter.color.computeLuminance() < 0.15
                                    ? AppColors.gold
                                    : chapter.color,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                fontSize: 13)),
                        const SizedBox(height: 6),
                        Text(stage.title,
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
                        const SizedBox(height: 10),
                        Text(stage.summary,
                            style: const TextStyle(
                                fontSize: 16.5, height: 1.45, color: AppColors.textSecondary)),
                        const SizedBox(height: 16),
                        _BranchProgress(stage: stage, answers: player.branchAnswers),
                        const SizedBox(height: 4),
                        Text(l.branchesProgress(answered, total),
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 54,
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.proYellow,
                              foregroundColor: Colors.black,
                              textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                            ),
                            onPressed: () {
                              ref.read(playerProvider.notifier).openStage(stage.id);
                              Navigator.pop(context);
                            },
                            child: Text(l.continueToQuestions),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 52,
                          width: double.infinity,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.goldLight,
                              side: const BorderSide(color: AppColors.gold, width: 1.4),
                              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                            onPressed: () => _read(context, ref),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.menu_book_rounded, size: 20),
                                const SizedBox(width: 8),
                                Text(l.readDetailed),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: freeRead
                                        ? AppColors.success.withValues(alpha: 0.18)
                                        : AppColors.gold.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    alreadyRead ? '✓' : (freeRead ? 'PRO' : '🔑 1'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: freeRead ? AppColors.success : AppColors.goldLight,
                                    ),
                                  ),
                                ),
                              ],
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

class _BranchProgress extends StatelessWidget {
  const _BranchProgress({required this.stage, required this.answers});

  final StoryStage stage;
  final Map<String, bool> answers;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < stage.branchQuestions.length; i++)
          Expanded(
            child: Container(
              height: 6,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: switch (answers[stage.branchId(i)]) {
                  true => AppColors.success,
                  false => AppColors.danger,
                  null => AppColors.surfaceHigh,
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// Cover photo, or a sport-colored placeholder until content arrives.
class StoryCover extends StatelessWidget {
  const StoryCover({super.key, required this.credit, required this.chapter});

  final ImageCredit? credit;
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    if (credit != null) return AgonImage(credit: credit!);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [chapter.color.withValues(alpha: 0.55), const Color(0xFF111114)],
        ),
      ),
      child: Center(
        child: Icon(chapter.sports.first.icon, size: 96, color: Colors.white.withValues(alpha: 0.28)),
      ),
    );
  }
}

/// Warm the next covers so the card opens instantly.
void precacheStageCovers(BuildContext context, Iterable<StoryStage> stages) {
  final w = MediaQuery.sizeOf(context).width;
  for (final s in stages) {
    final c = ImageCredits.byId(s.coverId);
    if (c != null) AgonImage.precache(context, c, w);
  }
}
