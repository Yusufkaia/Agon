import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/spring_button.dart';
import '../../data/models.dart';
import '../../state/mistakes_state.dart';

/// One-question sheet for branch and bonus questions on the Arena map.
/// [onAnswered] fires the moment an option is picked, so the answer counts
/// even if the sheet is swiped away afterwards.
class QuickQuestionSheet extends ConsumerStatefulWidget {
  const QuickQuestionSheet({
    super.key,
    required this.question,
    required this.label,
    required this.onAnswered,
  });

  final TriviaQuestion question;
  final String label;
  final ValueChanged<bool> onAnswered;

  static Future<void> show(
    BuildContext context,
    TriviaQuestion q, {
    required String label,
    required ValueChanged<bool> onAnswered,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickQuestionSheet(question: q, label: label, onAnswered: onAnswered),
    );
  }

  @override
  ConsumerState<QuickQuestionSheet> createState() => _QuickQuestionSheetState();
}

class _QuickQuestionSheetState extends ConsumerState<QuickQuestionSheet> {
  int? _picked;
  int _shake = 0;
  final _keys = List.generate(6, (_) => GlobalKey());

  TriviaQuestion get q => widget.question;

  void _pick(int i) {
    if (_picked != null) return;
    final ok = i == q.answerIndex;
    setState(() {
      _picked = i;
      if (!ok) _shake++;
    });
    widget.onAnswered(ok);
    if (ok) {
      Haptics.light();
      final c = Fx.centerOf(_keys[i]);
      if (c != null) FxBurst.at(context, c, color: AppColors.success, count: 24, radius: 90);
    } else {
      Haptics.heavy();
      ref.read(mistakesProvider.notifier).add(q.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final answered = _picked != null;
    final ok = _picked == q.answerIndex;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: q.sport.color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: q.sport.color.withValues(alpha: 0.6)),
                  ),
                  child: Text('${q.sport.emoji} ${widget.label}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(q.question,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.25)),
            const SizedBox(height: 18),
            for (var i = 0; i < q.options.length; i++)
              Padding(
                key: _keys[i],
                padding: const EdgeInsets.only(bottom: 10),
                child: ShakeX(
                  trigger: _picked == i && !ok ? _shake : null,
                  child: SpringButton(
                    onTap: () => _pick(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: !answered
                            ? AppColors.surfaceHigh
                            : i == q.answerIndex
                                ? AppColors.success.withValues(alpha: 0.18)
                                : i == _picked
                                    ? AppColors.danger.withValues(alpha: 0.18)
                                    : AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          width: 1.5,
                          color: !answered
                              ? AppColors.stroke
                              : i == q.answerIndex
                                  ? AppColors.success
                                  : i == _picked
                                      ? AppColors.danger
                                      : AppColors.stroke,
                        ),
                        boxShadow: answered && i == q.answerIndex
                            ? [BoxShadow(color: AppColors.success.withValues(alpha: 0.35), blurRadius: 18)]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(q.options[i],
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                          ),
                          if (answered && i == q.answerIndex)
                            const Icon(Icons.check_circle, color: AppColors.success)
                          else if (answered && i == _picked)
                            const Icon(Icons.cancel, color: AppColors.danger),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              child: !answered
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          ok ? l.correctAnswer : l.wrongAnswer(q.options[q.answerIndex]),
                          style: TextStyle(
                            color: ok ? AppColors.success : AppColors.danger,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        if (q.explanation != null) ...[
                          const SizedBox(height: 4),
                          Text(q.explanation!,
                              style: const TextStyle(color: AppColors.textSecondary)),
                        ],
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.proYellow,
                              foregroundColor: Colors.black,
                              textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: Text(l.next),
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
