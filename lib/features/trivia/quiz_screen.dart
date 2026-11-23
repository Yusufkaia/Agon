import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/scene/scene_background.dart';
import '../../core/ios_ui.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/credited_photo.dart';
import '../../core/widgets/photo_tile.dart' show photoTextShadow;
import '../../core/widgets/shimmer_effect.dart';
import '../../core/widgets/spring_button.dart';
import '../../core/widgets/tactic_background.dart';
import '../../data/image_credits.dart';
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
    this.imageId,
  });

  final String title;
  final List<TriviaQuestion> questions;
  final int starReward;
  final int xpPerCorrect;

  /// Review mode removes questions from mistakes when answered correctly.
  final bool isReview;

  /// The pack's photo, shown as the header band (none for Arena/review quizzes).
  final String? imageId;

  static Future<int?> open(
    BuildContext context, {
    required String title,
    required List<TriviaQuestion> questions,
    required int starReward,
    bool isReview = false,
    String? imageId,
  }) {
    return Navigator.of(context).push<int>(
      IosUi.page(
        QuizScreen(
          title: title,
          questions: questions,
          starReward: starReward,
          isReview: isReview,
          imageId: imageId,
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
  int _earnedStars = 0;

  /// Per question: right (true) / wrong (false); the progress dots show it.
  final _results = <bool>[];

  TriviaQuestion get _q => widget.questions[_index];

  void _pick(int i) {
    if (_picked != null) return;
    final ok = i == _q.answerIndex;
    ok ? Haptics.light() : Haptics.heavy();
    setState(() {
      _picked = i;
      _results.add(ok);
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
    setState(() {
      _finished = true;
      _earnedStars = stars;
    });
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
    final credit = ImageCredits.byId(widget.imageId);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: TacticBackground(
        set: FigureSet.answerCards,
        child: Column(
          children: [
            _Header(
              title: widget.title,
              credit: credit,
              subtitle: _finished ? null : context.l10n.questionOf(_index + 1, widget.questions.length),
              onClose: () => Navigator.pop(context, _finished ? _correct : null),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _finished ? _result() : _question(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One segment per question: green / red once answered, gold for the current one.
  Widget _progress() {
    final total = widget.questions.length;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: i < _results.length
                    ? (_results[i] ? AppColors.success : AppColors.danger)
                    : i == _index
                        ? AppColors.gold
                        : AppColors.surfaceHigh,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _question() {
    final l = context.l10n;
    final total = widget.questions.length;
    final answered = _picked != null;
    final right = answered && _picked == _q.answerIndex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        _progress(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 22, bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _q.question,
                  style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.25),
                ),
                const SizedBox(height: 22),
                for (var i = 0; i < _q.options.length; i++) _option(i),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: !answered
                      ? const SizedBox.shrink()
                      : _Feedback(
                          key: ValueKey(_q.id),
                          right: right,
                          title: right ? l.quizCorrectFeedback : l.quizWrongTitle,
                          answer: right ? null : l.quizWrongFeedback(_q.options[_q.answerIndex]),
                          explanation: _q.explanation,
                          xp: right ? l.quizXp(widget.xpPerCorrect) : null,
                        ),
                ),
              ],
            ),
          ),
        ),
        AnimatedOpacity(
          opacity: answered ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.proYellow,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              onPressed: answered ? _next : null,
              child: Text(_index + 1 < total ? l.next : l.seeResults),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _option(int i) {
    Color border = AppColors.stroke;
    Color fill = AppColors.surface;
    Color letterBg = AppColors.surfaceHigh;
    Color letterFg = AppColors.textSecondary;
    final isPicked = _picked == i;
    final isAnswer = i == _q.answerIndex;
    if (_picked != null) {
      if (isAnswer) {
        border = AppColors.success;
        fill = AppColors.success.withValues(alpha: 0.16);
        letterBg = AppColors.success;
        letterFg = Colors.black;
      } else if (isPicked) {
        border = AppColors.danger;
        fill = AppColors.danger.withValues(alpha: 0.16);
        letterBg = AppColors.danger;
        letterFg = Colors.white;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border, width: isPicked ? 2.0 : 1.2),
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: letterBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      String.fromCharCode(65 + i), // A, B, C, D
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: letterFg),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _q.options[i],
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (_picked != null && isAnswer)
                    const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 22)
                  else if (_picked != null && isPicked && !isAnswer)
                    const Icon(Icons.cancel_rounded, color: AppColors.danger, size: 22),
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
    final pct = NumberFormat.percentPattern(Localizations.localeOf(context).toString())
        .format(total == 0 ? 0 : _correct / total);
    return Column(
      children: [
        const SizedBox(height: 12),
        _progress(),
        const Spacer(),
        Stack(
          alignment: Alignment.center,
          children: [
            if (perfect) const SunburstRays(size: 240, color: AppColors.gold, rayCount: 16),
            ShimmerGlow(
              color: AppColors.goldLight,
              child: Icon(perfect ? Icons.emoji_events : Icons.sports_score, size: 88, color: AppColors.goldLight),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          l.correctOf(_correct, total),
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -0.5),
        ),
        const SizedBox(height: 4),
        Text(l.quizAccuracy(pct), style: const TextStyle(color: AppColors.textSecondary, fontSize: 15)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.stroke),
          ),
          child: Column(
            children: [
              Text(l.quizEarned, style: AppText.caption),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Reward(text: l.quizStars(_earnedStars), color: AppColors.proYellow),
                  const SizedBox(width: 10),
                  _Reward(text: l.quizXp(_correct * widget.xpPerCorrect), color: AppColors.goldLight),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          perfect ? l.perfect : l.mistakesAdded,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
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
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.proYellow.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(l.ok, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 17)),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Close button + title, on the pack's photo when there is one.
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onClose, this.credit, this.subtitle});
  final String title;
  final String? subtitle;
  final ImageCredit? credit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final close = Semantics(
      button: true,
      label: MaterialLocalizations.of(context).closeButtonTooltip,
      child: GestureDetector(
        onTap: onClose,
        child: Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
          child: const Icon(Icons.close_rounded, size: 20, color: Colors.white),
        ),
      ),
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.1, shadows: photoTextShadow),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!,
              style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, shadows: photoTextShadow)),
        ],
      ],
    );
    if (credit == null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, top + 8, 20, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: texts),
            const SizedBox(width: 12),
            close,
          ],
        ),
      );
    }
    return SizedBox(
      height: top + 150,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CreditedPhoto(credit: credit!),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.45, 1],
                  colors: [Color(0x66000000), Color(0x33000000), AppColors.background],
                ),
              ),
            ),
          ),
          Positioned(top: top + 8, right: 20, child: close),
          Positioned(left: 20, right: 20, bottom: 6, child: texts),
        ],
      ),
    );
  }
}

/// After an answer: right/wrong, the correct answer and the one-line explanation.
class _Feedback extends StatelessWidget {
  const _Feedback({super.key, required this.right, required this.title, this.answer, this.explanation, this.xp});
  final bool right;
  final String title;
  final String? answer;
  final String? explanation;
  final String? xp;

  @override
  Widget build(BuildContext context) {
    final color = right ? AppColors.success : AppColors.danger;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(right ? Icons.check_circle_rounded : Icons.info_outline_rounded, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 16))),
              if (xp != null)
                Text(xp!, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.goldLight)),
            ],
          ),
          if (answer != null) ...[
            const SizedBox(height: 6),
            Text(answer!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
          if (explanation != null && explanation!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(explanation!, style: const TextStyle(color: AppColors.textSecondary, height: 1.3)),
          ],
        ],
      ),
    );
  }
}

class _Reward extends StatelessWidget {
  const _Reward({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
      );
}
