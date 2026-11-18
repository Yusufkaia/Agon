import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scene/scene_background.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/layout.dart';
import '../../data/content.dart';
import '../../data/models.dart';
import '../../state/entitlements.dart';
import '../guess/guess_controller.dart';
import '../guess/guess_screen.dart';
import '../../state/history_state.dart';
import '../../state/mistakes_state.dart';
import 'quiz_history_screen.dart';
import 'quiz_screen.dart';

/// Match center: trending hero, quick actions, for-you quizzes, categories.
class TriviaScreen extends ConsumerStatefulWidget {
  const TriviaScreen({super.key});

  @override
  ConsumerState<TriviaScreen> createState() => _TriviaScreenState();
}

class _TriviaScreenState extends ConsumerState<TriviaScreen> {
  final _heroCtrl = PageController(viewportFraction: 0.94);
  int _heroPage = 0;
  SportType? _sportFilter;
  bool _searching = false;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _heroCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Quiz> get _searchResults {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final seen = <String>{};
    return [
      for (final quiz in [...Content.heroes, ...Content.forYou])
        if (quiz.title.toLowerCase().contains(q) && seen.add(quiz.id)) quiz,
    ];
  }

  void _play(Quiz quiz) => QuizScreen.open(
    context,
    title: quiz.title,
    questions: quiz.questions,
    starReward: quiz.starReward,
  );

  void _reviewMistakes() {
    final qs = ref.read(mistakesProvider.notifier).questions;
    if (qs.isEmpty) {
      AppToast.show(
        context,
        context.l10n.noMistakes,
        icon: Icons.check_circle_outline_rounded,
        color: AppColors.success,
      );
      return;
    }
    QuizScreen.open(
      context,
      title: context.l10n.fixMistakesTitle,
      questions: qs,
      starReward: 5,
      isReview: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mistakes = ref.watch(mistakesProvider).length;
    final played = ref.watch(quizHistoryProvider).length;
    final pad = Chrome.contentPadding(context);
    final forYou = Content.forYou
        .where((q) => _sportFilter == null || q.sport == _sportFilter)
        .toList();

    return ScrollScene(
      // Question marks → scoreboards → answer cards as you scroll (D2).
      resolve: SceneResolvers.cycle(const [
        FigureSet.trivia,
        FigureSet.scoreboard,
        FigureSet.answerCards,
      ], every: 520),
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.only(top: pad.top, bottom: pad.bottom),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(l.tabTrivia, style: AppText.largeTitle),
                const Spacer(),
                Semantics(
                  button: true,
                  label: l.searchQuizzes,
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _searching = !_searching;
                      if (!_searching) _searchCtrl.clear();
                    }),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: _searching ? AppColors.gold : AppColors.surface,
                      child: Icon(_searching ? Icons.close_rounded : Icons.search,
                          color: _searching ? Colors.black : AppColors.goldLight),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_searching) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l.searchQuizzes,
                  prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (_searchCtrl.text.trim().isNotEmpty)
              if (_searchResults.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l.searchNoResults, style: AppText.caption),
                )
              else
                SizedBox(
                  height: 176,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _QuizCard(quiz: _searchResults[i], onTap: _play),
                  ),
                ),
          ],
          const SizedBox(height: 10),
          // Guess lives here now: the most eye-catching block of Trivia.
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _MysteryAthleteCard(),
          ),
          _sectionTitle(l.trending),
          SizedBox(
            height: 172,
            child: PageView.builder(
              controller: _heroCtrl,
              itemCount: Content.heroes.length,
              onPageChanged: (i) => setState(() => _heroPage = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _HeroCard(quiz: Content.heroes[i], onPlay: _play),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < Content.heroes.length; i++)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _heroPage ? Colors.white : AppColors.textMuted,
                  ),
                ),
            ],
          ),
          _sectionTitle(l.quickActions),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    title: l.fixMistakes,
                    icon: Icons.assignment_late_outlined,
                    badge: '$mistakes',
                    onTap: _reviewMistakes,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    title: l.quizHistory,
                    subtitle: l.quizCount(played),
                    icon: Icons.history_rounded,
                    onTap: () =>
                        Navigator.of(context)
                            .push(IosUi.page(const QuizHistoryScreen())),
                  ),
                ),
              ],
            ),
          ),
          _sectionTitle(l.forYou),
          SizedBox(
            height: 176,
            child: forYou.isEmpty
                ? Center(
                    child: Text(
                      l.noContent,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: forYou.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) =>
                        _QuizCard(quiz: forYou[i], onTap: _play),
                  ),
          ),
          _sectionTitle(l.categories),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: SportType.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final s = SportType.values[i];
                final selected = _sportFilter == s;
                return GestureDetector(
                  onTap: () =>
                      setState(() => _sportFilter = selected ? null : s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.gold : AppColors.surface,
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Text(
                      '${s.label(l)} ${s.emoji}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.black : AppColors.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
    child: Text(text, style: AppText.section),
  );
}

/// Entry to the Guess game (formerly its own tab). Never shows the athlete
/// or the sport before a correct guess.
class _MysteryAthleteCard extends ConsumerWidget {
  const _MysteryAthleteCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final g = ref.watch(guessProvider);
    final maxQ = ref.watch(entitlementsProvider).guessQuestionsPerCase;
    final solved = g.status == GuessStatus.won;
    final left = (maxQ - g.questionsUsed).clamp(0, maxQ);
    return Semantics(
      button: true,
      label: '${l.mysteryAthlete}. ${l.mysteryAthleteSub}',
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(IosUi.page(const GuessScreen())),
        child: Container(
          constraints: const BoxConstraints(minHeight: 158),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.55), width: 1.2),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2B2416), Color(0xFF16161A), Color(0xFF0E0E10)],
            ),
          ),
          child: Stack(
            children: [
              // Hidden athlete: a silhouette with a question mark, no likeness.
              Positioned(
                right: -10,
                bottom: -18,
                child: Icon(Icons.person_rounded, size: 170, color: Colors.white.withValues(alpha: 0.07)),
              ),
              Positioned(
                right: 46,
                top: 26,
                child: Text('?',
                    style: TextStyle(
                        fontSize: 64, fontWeight: FontWeight.w900, color: AppColors.goldLight.withValues(alpha: 0.85))),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.record_voice_over_outlined, size: 18, color: AppColors.goldLight),
                        const SizedBox(width: 6),
                        Text(
                          g.gameCase == null ? '#—' : '#${g.gameCase!.caseNumber}',
                          style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(l.mysteryAthlete,
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.05)),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 210,
                      child: Text(l.mysteryAthleteSub, maxLines: 2, style: AppText.caption),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          decoration: BoxDecoration(
                            color: AppColors.proYellow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(l.mysteryPlay,
                              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 15)),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          solved ? '✓ ${l.mysterySolved}' : l.mysteryQuestionsLeft(left),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: solved ? AppColors.success : AppColors.textSecondary,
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
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.quiz, required this.onPlay});
  final Quiz quiz;
  final ValueChanged<Quiz> onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.stroke),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: quiz.colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            top: 6,
            child: Icon(
              quiz.icon,
              size: 120,
              color: Colors.white.withValues(alpha: 0.22),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    context.l10n.trending,
                    style: const TextStyle(
                      color: AppColors.goldLight,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 230,
                  child: Text(
                    quiz.title,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.proYellow,
                      foregroundColor: Colors.black,
                      padding: EdgeInsets.zero,
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: () => onPlay(quiz),
                    child: Text(context.l10n.playNow),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.badge,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 96,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.stroke),
        ),
        child: Row(
          children: [
            Expanded(
              // Scales down instead of overflowing (long DE labels, large text).
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: AppText.cardTitle.copyWith(fontSize: 19)),
                    if (subtitle != null) Text(subtitle!, style: AppText.caption),
                  ],
                ),
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 40, color: AppColors.goldLight),
                if (badge != null)
                  Positioned(
                    right: -8,
                    top: -10,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: AppColors.surfaceHigh,
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.quiz, required this.onTap});
  final Quiz quiz;
  final ValueChanged<Quiz> onTap;

  @override
  Widget build(BuildContext context) {
    final d = quiz.difficulty;
    return GestureDetector(
      onTap: () => onTap(quiz),
      child: Container(
        width: 190,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.stroke),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: quiz.colors,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 8,
              bottom: 36,
              child: Icon(
                quiz.icon,
                size: 64,
                color: Colors.white.withValues(alpha: 0.3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          quiz.title,
                          maxLines: 3,
                          style: AppText.cardTitle,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: d.color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: d.color.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Text(
                          d.label,
                          style: TextStyle(
                            color: d.color,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    '⭐ ${quiz.starReward}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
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
