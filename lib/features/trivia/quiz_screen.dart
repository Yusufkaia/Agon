import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/scene/scene_background.dart';
import '../../core/ios_ui.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/shimmer_effect.dart';
import '../../core/widgets/spring_button.dart';
import '../../core/widgets/tactic_background.dart';
import '../../data/models.dart';
import '../../state/history_state.dart';
import '../../state/mistakes_state.dart';
import '../../state/player_state.dart';

/// Generic multiple-choice quiz runner used by Trivia, Arena final and bonus.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({
    super.key,
    required this.title,
    required this.questions,
    required this.starReward,
    this.xpPerCorrect = 5,
    this.isReview = false,
  });

  final String title;
  final List<TriviaQuestion> questions;
  final int starReward;
  final int xpPerCorrect;

  /// Review mode removes questions from mistakes when answered correctly.
  final bool isReview;

  static Future<int?> open(
    BuildContext context, {
    required String title,
    required List<TriviaQuestion> questions,
    required int starReward,
    bool isReview = false,
  }) {
    return Navigator.of(context).push<int>(
      IosUi.page(
        QuizScreen(
          title: title,
          questions: questions,
          starReward: starReward,
          isReview: isReview,
        ),
        fullscreen: true,
      ),
    );
  }

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  int _index = 0;
  int? _picked;
  int _correct = 0;
  bool _finished = false;

  TriviaQuestion get _q => widget.questions[_index];

  void _pick(int i) {
    if (_picked != null) return;
    final ok = i == _q.answerIndex;
    ok ? Haptics.light() : Haptics.heavy();
    setState(() {
      _picked = i;
      if (ok) _correct++;
    });
    final mistakes = ref.read(mistakesProvider.notifier);
    if (ok) {
      if (widget.isReview) mistakes.remove(_q.id);
    } else {
      mistakes.add(_q.id);
    }
  }

  void _next() {
    if (_index + 1 < widget.questions.length) {
      setState(() {
        _index++;
        _picked = null;
      });
      return;
    }
    final player = ref.read(playerProvider.notifier);
    final total = widget.questions.length;
    final perfect = _correct == total;
    final stars = perfect
        ? widget.starReward
        : (widget.starReward * _correct ~/ total);
    player
      ..recordCorrect(_correct)
      ..addReward(stars: stars, xp: _correct * widget.xpPerCorrect)
      ..completeDailyTask();
    final sports = widget.questions.map((q) => q.sport).toSet();
    ref
        .read(quizHistoryProvider.notifier)
        .add(
          QuizRecord(
            title: widget.title,
            sport: sports.length == 1 ? sports.first : null,
            correct: _correct,
            total: total,
            stars: stars,
            playedAt: DateTime.now(),
          ),
        );
    setState(() => _finished = true);
    if (perfect) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        CelebrationOverlay.show(context);
        AppHud.show(
          context,
          icon: Icons.emoji_events_rounded,
          label: '+$stars ⭐',
          color: AppColors.goldLight,
        );
      });
    } else if (stars > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        CelebrationOverlay.show(
          context,
          duration: const Duration(milliseconds: 1800),
          heavyHaptics: false,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TacticBackground(
        set: FigureSet.answerCards,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _finished ? _result() : _question(),
          ),
        ),
      ),
    );
  }

  Widget _header() => Row(
    children: [
      IconButton(
        onPressed: () => Navigator.pop(context, _finished ? _correct : null),
        icon: const Icon(Icons.close),
      ),
      Expanded(
        child: Text(
          widget.title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ),
      const SizedBox(width: 48),
    ],
  );

  Widget _question() {
    final l = context.l10n;
    final total = widget.questions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (_index + (_picked != null ? 1 : 0)) / total,
            minHeight: 8,
            backgroundColor: AppColors.surfaceHigh,
            color: AppColors.gold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.questionOf(_index + 1, total),
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 28),
        Text(
          _q.question,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 28),
        for (var i = 0; i < _q.options.length; i++) _option(i),
        if (_picked != null && _q.explanation != null) ...[
          const SizedBox(height: 8),
          Text(
            _q.explanation!,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
        const Spacer(),
        AnimatedOpacity(
          opacity: _picked == null ? 0 : 1,
          duration: const Duration(milliseconds: 200),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.proYellow,
                foregroundColor: Colors.black,
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              onPressed: _picked == null ? null : _next,
              child: Text(_index + 1 < total ? l.next : l.seeResults),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _option(int i) {
    Color border = AppColors.stroke;
    Color fill = AppColors.surface;
    final isPicked = _picked == i;
    final isAnswer = i == _q.answerIndex;
    if (_picked != null) {
      if (isAnswer) {
        border = AppColors.success;
        fill = AppColors.success.withValues(alpha: 0.18);
      } else if (isPicked) {
        border = AppColors.danger;
        fill = AppColors.danger.withValues(alpha: 0.18);
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      // Wrong pick shakes (D3); key per question so it re-triggers.
      child: ShakeX(
        trigger: isPicked && !isAnswer ? '${_q.id}-$i' : null,
        child: ShockwaveRing(
          color: border,
          active: isPicked,
          child: SpringButton(
            onTap: _picked == null ? () => _pick(i) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border, width: isPicked ? 2.0 : 1.4),
                boxShadow: [
                  if (_picked != null && isAnswer)
                    BoxShadow(
                      color: AppColors.success.withValues(alpha: 0.35),
                      blurRadius: 18,
                    ),
                  if (_picked != null && isPicked && !isAnswer)
                    BoxShadow(
                      color: AppColors.danger.withValues(alpha: 0.35),
                      blurRadius: 18,
                    ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _q.options[i],
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_picked != null && isAnswer)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                      size: 22,
                    )
                  else if (_picked != null && isPicked && !isAnswer)
                    const Icon(
                      Icons.cancel_rounded,
                      color: AppColors.danger,
                      size: 22,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _result() {
    final l = context.l10n;
    final total = widget.questions.length;
    final perfect = _correct == total;
    return Column(
      children: [
        _header(),
        const Spacer(),
        Stack(
          alignment: Alignment.center,
          children: [
            if (perfect)
              const SunburstRays(
                size: 260,
                color: AppColors.gold,
                rayCount: 16,
              ),
            ShimmerGlow(
              color: AppColors.goldLight,
              child: Icon(
                perfect ? Icons.emoji_events : Icons.sports_score,
                size: 96,
                color: AppColors.goldLight,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          l.correctOf(_correct, total),
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          perfect ? l.perfect : l.mistakesAdded,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 16),
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: SpringButton(
            onTap: () => Navigator.pop(context, _correct),
            child: Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.proYellow,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.proYellow.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                l.ok,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
