import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/layout.dart';
import '../../data/content.dart';
import '../../data/models.dart';
import '../../state/analysis_state.dart';
import '../../state/entitlements.dart';
import '../../state/history_state.dart';
import '../../state/player_state.dart';
import '../pro/paywall_sheet.dart';
import '../settings/settings_screen.dart';

/// Ready-made avatars: a sport icon on a colour (no photos, no uploads).
const profileAvatars = <(IconData, Color)>[
  (Icons.sports_soccer_rounded, Color(0xFF2E9E5B)),
  (Icons.sports_basketball_rounded, Color(0xFFE0782F)),
  (Icons.sports_tennis_rounded, Color(0xFFB8C93A)),
  (Icons.sports_volleyball_rounded, Color(0xFF3B82C4)),
  (Icons.sports_motorsports_rounded, Color(0xFFD64545)),
  (Icons.emoji_events_rounded, Color(0xFFD9A93B)),
  (Icons.bolt_rounded, Color(0xFF8E5BD6)),
  (Icons.local_fire_department_rounded, Color(0xFFE8553A)),
  (Icons.star_rounded, Color(0xFF2FA7A0)),
];

/// Everything the profile shows, derived from the stored states.
class ProfileStats {
  const ProfileStats({
    required this.accuracy,
    required this.quizzes,
    required this.arenaDone,
    required this.arenaTotal,
    required this.cases,
    required this.analyses,
    required this.bestScore,
    required this.longestStreak,
    required this.correct,
    required this.level,
    required this.season1Done,
  });

  /// 0–100, null before the first quiz.
  final int? accuracy;
  final int quizzes;
  final int arenaDone;
  final int arenaTotal;
  final int cases;
  final int analyses;
  final int? bestScore;
  final int longestStreak;
  final int correct;
  final int level;
  final bool season1Done;

  factory ProfileStats.of(PlayerState p, List<QuizRecord> history, List<int> scores) {
    final total = history.fold(0, (a, r) => a + r.total);
    final right = history.fold(0, (a, r) => a + r.correct);
    final stages = [for (final c in Content.chapters) ...c.stages];
    final season1 = Content.chapters.where((c) => c.season == 1);
    return ProfileStats(
      accuracy: total == 0 ? null : (right * 100 / total).round(),
      quizzes: history.length,
      arenaDone: stages.where((s) => p.completedStages.contains(s.id)).length,
      arenaTotal: stages.length,
      cases: p.solvedEvents,
      analyses: scores.length,
      bestScore: scores.isEmpty ? null : scores.reduce((a, b) => a > b ? a : b),
      longestStreak: p.longestStreak,
      correct: p.correctAnswers,
      level: p.level,
      season1Done: season1.isNotEmpty && season1.every((c) => p.completedChapters.contains(c.id)),
    );
  }

  /// (unlocked, icon, title, how to earn) — order is the display order.
  List<(bool, IconData, String, String)> badges(BuildContext context) {
    final l = context.l10n;
    return [
      (quizzes > 0, Icons.quiz_rounded, l.badgeFirstQuiz, l.badgeFirstQuizDesc),
      (correct >= 100, Icons.track_changes_rounded, l.badgeSharp, l.badgeSharpDesc),
      (longestStreak >= 7, Icons.local_fire_department_rounded, l.badgeStreak, l.badgeStreakDesc),
      (cases > 0, Icons.folder_special_rounded, l.badgeCase, l.badgeCaseDesc),
      (analyses > 0, Icons.videocam_rounded, l.badgeAnalysis, l.badgeAnalysisDesc),
      ((bestScore ?? 0) >= 85, Icons.workspace_premium_rounded, l.badgeElite, l.badgeEliteDesc),
      (season1Done, Icons.emoji_events_rounded, l.badgeSeason, l.badgeSeasonDesc),
      (level >= 10, Icons.military_tech_rounded, l.badgeLevel, l.badgeLevelDesc),
    ];
  }
}

/// Player card, stats, badges and favourite sports.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider);
    final isPro = ref.watch(entitlementsProvider).isPro;
    final history = ref.watch(quizHistoryProvider);
    final scores = [for (final r in ref.watch(analysisProvider).reports) r.score];
    final stats = ProfileStats.of(p, history, scores);
    final l = context.l10n;
    final pad = Chrome.contentPadding(context);
    // Earned badges first.
    final badges = [...stats.badges(context).where((b) => b.$1), ...stats.badges(context).where((b) => !b.$1)];
    final unlocked = badges.where((b) => b.$1).length;

    return ScrollScene(
      // Jerseys → medals → stat charts as you scroll (D2).
      resolve: SceneResolvers.cycle(const [FigureSet.jerseys, FigureSet.medals, FigureSet.charts], every: 480),
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: pad,
        children: [
          Row(
            children: [
              Expanded(child: Text(l.tabProfile, style: AppText.largeTitle)),
              Semantics(
                button: true,
                label: l.settingsTitle,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(IosUi.page(const SettingsScreen())),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: const Icon(Icons.settings_outlined, color: AppColors.textPrimary, size: 21),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _IdentityCard(p: p, isPro: isPro),
          const SizedBox(height: 22),
          Text(l.progressTitle, style: AppText.section),
          const SizedBox(height: 10),
          _StatsGrid(stats: stats),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: Text(l.badgesTitle, style: AppText.section)),
              Text(l.badgesProgress(unlocked, badges.length), style: AppText.caption),
            ],
          ),
          const SizedBox(height: 10),
          _Badges(badges: badges),
          const SizedBox(height: 22),
          Text(l.favouriteSports, style: AppText.section),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in SportType.values)
                _SportChip(
                  sport: s,
                  selected: p.favouriteSports.contains(s),
                  onTap: () {
                    Haptics.selection();
                    ref.read(playerProvider.notifier).toggleFavourite(s);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IdentityCard extends ConsumerWidget {
  const _IdentityCard({required this.p, required this.isPro});
  final PlayerState p;
  final bool isPro;

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final c = TextEditingController(text: p.username);
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.profileEditName, style: AppText.section),
            const SizedBox(height: 14),
            TextField(
              controller: c,
              autofocus: true,
              maxLength: PlayerController.maxNameLength,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'[\n\r]'))],
              onSubmitted: (v) => Navigator.of(ctx).pop(v),
              decoration: InputDecoration(
                hintText: l.profileNameHint,
                filled: true,
                fillColor: AppColors.surfaceHigh,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.proYellow,
                  foregroundColor: Colors.black,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                onPressed: () => Navigator.of(ctx).pop(c.text),
                child: Text(l.profileSave),
              ),
            ),
          ],
        ),
      ),
    );
    c.dispose();
    if (name != null) ref.read(playerProvider.notifier).setUsername(name);
  }

  Future<void> _pickAvatar(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.profileChooseAvatar, style: AppText.section),
              const SizedBox(height: 16),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (var i = 0; i < profileAvatars.length; i++)
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(i),
                      child: _Avatar(index: i, size: 62, selected: i == p.avatar),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      Haptics.selection();
      ref.read(playerProvider.notifier).setAvatar(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Semantics(
                button: true,
                label: l.profileChooseAvatar,
                child: GestureDetector(
                  onTap: () => _pickAvatar(context, ref),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _Avatar(index: p.avatar, size: 70),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceHigh,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.surface, width: 2),
                          ),
                          child: const Icon(Icons.edit_rounded, size: 13, color: AppColors.goldLight),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: true,
                      label: l.profileEditName,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _editName(context, ref),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.username,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.edit_outlined, size: 16, color: AppColors.textMuted),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _Tag(text: l.levelShort(p.level), color: AppColors.goldLight),
                        const SizedBox(width: 6),
                        if (isPro)
                          const _Tag(text: 'PRO', color: Colors.black, fill: AppColors.proYellow)
                        else
                          GestureDetector(
                            onTap: () => PaywallSheet.show(context),
                            child: _Tag(text: l.proButton, color: AppColors.proYellow),
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l.streakDays(p.streak),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: p.levelXp / PlayerState.xpPerLevel,
                    minHeight: 10,
                    backgroundColor: AppColors.background,
                    color: AppColors.gold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                l.levelXp(p.level, p.levelXp, PlayerState.xpPerLevel),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.index, required this.size, this.selected = false});
  final int index;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = profileAvatars[index.clamp(0, profileAvatars.length - 1)];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.55)!],
        ),
        border: Border.all(color: selected ? AppColors.goldLight : AppColors.gold.withValues(alpha: 0.7), width: selected ? 3 : 2),
      ),
      child: Icon(icon, size: size * 0.52, color: Colors.white),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, this.fill});
  final String text;
  final Color color;
  final Color? fill;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: fill ?? color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: fill == null ? Border.all(color: color.withValues(alpha: 0.5)) : null,
        ),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
      );
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tiles = <(IconData, Color, String, String, String?)>[
      (Icons.track_changes_rounded, const Color(0xFFFFC53D), l.statAccuracy,
          stats.accuracy == null
              ? '—'
              : NumberFormat.percentPattern(Localizations.localeOf(context).toString()).format(stats.accuracy! / 100),
          null),
      (Icons.quiz_outlined, const Color(0xFF8FB4FF), l.statQuizzes, '${stats.quizzes}', null),
      (Icons.auto_stories_outlined, AppColors.goldLight, l.statArena, '${stats.arenaDone}/${stats.arenaTotal}', null),
      (Icons.local_fire_department_rounded, const Color(0xFFFF6B2C), l.statLongest, '${stats.longestStreak}', null),
      (Icons.folder_special_outlined, const Color(0xFFB98CFF), l.statCases, '${stats.cases}', null),
      (Icons.videocam_outlined, AppColors.success, l.statAnalyses, '${stats.analyses}',
          stats.bestScore == null ? null : l.statBestScore(stats.bestScore!)),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.1,
      padding: EdgeInsets.zero,
      children: [
        for (final (icon, color, label, value, sub) in tiles)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.stroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.14)),
                  child: Icon(icon, size: 19, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                            // Secondary figure (e.g. best score) sits beside the value, not in the label.
                            if (sub != null) ...[
                              const SizedBox(width: 6),
                              Text(sub,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                            ],
                          ],
                        ),
                      ),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges({required this.badges});
  final List<(bool, IconData, String, String)> badges;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 8,
      childAspectRatio: 0.78,
      padding: EdgeInsets.zero,
      children: [
        for (final (on, icon, title, desc) in badges)
          Semantics(
            label: '$title. $desc',
            child: GestureDetector(
              onTap: () => IosUi.alert(context, title: title, message: desc, primaryLabel: context.l10n.close),
              child: Column(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: on ? AppColors.goldGradient : null,
                      color: on ? null : AppColors.surface,
                      border: Border.all(color: on ? AppColors.goldLight : AppColors.stroke, width: 1.4),
                    ),
                    child: Icon(on ? icon : Icons.lock_outline_rounded,
                        size: on ? 28 : 22, color: on ? Colors.black : AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      color: on ? AppColors.textPrimary : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SportChip extends StatelessWidget {
  const _SportChip({required this.sport, required this.selected, required this.onTap});
  final SportType sport;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.gold.withValues(alpha: 0.2) : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? AppColors.gold : AppColors.stroke),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(sport.icon, size: 17, color: selected ? AppColors.goldLight : AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(sport.label(context.l10n), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              if (selected) ...[
                const SizedBox(width: 4),
                const Icon(Icons.check_rounded, size: 16, color: AppColors.goldLight),
              ],
            ],
          ),
        ),
      );
}
