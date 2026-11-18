import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scene/scene_background.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/tactic_background.dart';
import '../../data/models.dart';
import '../../state/entitlements.dart';
import '../../state/history_state.dart';

/// Played quizzes + accuracy per sport. Free tier sees the last N days
/// (Entitlements.historyDays); Pro sees everything.
class QuizHistoryScreen extends ConsumerWidget {
  const QuizHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final ent = ref.watch(entitlementsProvider);
    final all = ref.watch(quizHistoryProvider);
    final days = ent.historyDays;
    final records = days == null
        ? all
        : all
            .where((r) => DateTime.now().difference(r.playedAt).inDays < days)
            .toList();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final fmt = DateFormat.MMMd(locale).add_Hm();

    // Accuracy by sport.
    final stats = <SportType, (int, int)>{};
    for (final r in records) {
      if (r.sport == null) continue;
      final (c, t) = stats[r.sport!] ?? (0, 0);
      stats[r.sport!] = (c + r.correct, t + r.total);
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(l.quizHistoryTitle),
      ),
      body: TacticBackground(
        set: FigureSet.scoreboard,
        child: records.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(l.historyEmpty,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 16)),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (stats.isNotEmpty) ...[
                    Text(l.accuracyBySport,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    for (final e in stats.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 120,
                              child: Text('${e.key.emoji} ${e.key.label(l)}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: e.value.$2 == 0 ? 0 : e.value.$1 / e.value.$2,
                                  minHeight: 10,
                                  backgroundColor: AppColors.surfaceHigh,
                                  color: e.key.color,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text('%${(e.value.$2 == 0 ? 0 : e.value.$1 * 100 ~/ e.value.$2)}'),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  for (final r in records)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Row(
                        children: [
                          Text(r.sport?.emoji ?? '🏆', style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.title,
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(fmt.format(r.playedAt),
                                    style: const TextStyle(
                                        color: AppColors.textSecondary, fontSize: 13)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(l.correctOf(r.correct, r.total),
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('+${r.stars} ⭐',
                                  style: const TextStyle(color: AppColors.goldLight)),
                            ],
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
