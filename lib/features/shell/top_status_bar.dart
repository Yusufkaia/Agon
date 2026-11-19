import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../state/player_state.dart';
import '../pro/paywall_sheet.dart';
import '../shop/shop_sheet.dart';

/// Fixed chips: 🔥 streak, 🚩 daily tasks, ⭐ stars (opens Shop), Agon Pro.
class TopStatusBar extends ConsumerWidget {
  const TopStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider);
    final l = context.l10n;
    return SizedBox(
      height: Chrome.topBarHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            // Scales down instead of overflowing (long German labels, SE).
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    IgniteOnIncrease(
                      value: p.streak,
                      child: _StatChip(
                        key: FxTargets.streak,
                        label: l.statStreak,
                        emoji: '🔥',
                        value: '${p.streak}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatChip(
                      label: l.statDaily,
                      emoji: '🚩',
                      value: '${p.dailyDone}/${p.dailyTotal}',
                      onTap: () => _showDaily(context, p),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _StatChip(
              key: FxTargets.stars,
              label: l.statStars,
              emoji: '⭐',
              value: '${p.stars}',
              rolling: p.stars,
              onTap: () => ShopSheet.show(context),
            ),
            const SizedBox(width: 8),
            _ProButton(isPro: p.isPro, label: p.isPro ? l.proActive : l.proButton, onTap: () => PaywallSheet.show(context)),
          ],
        ),
      ),
    );
  }

  void _showDaily(BuildContext context, PlayerState p) {
    final l = context.l10n;
    final tasks = [l.dailyTask1, l.dailyTask2, l.dailyTask3];
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.dailyTitle,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(l.dailySubtitle,
                  style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              for (var i = 0; i < tasks.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    i < p.dailyDone ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: i < p.dailyDone ? AppColors.success : AppColors.textMuted,
                  ),
                  title: Text(tasks[i]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    super.key,
    required this.label,
    required this.emoji,
    required this.value,
    this.rolling,
    this.onTap,
  });

  final String label;
  final String emoji;
  final String value;

  /// When set, the number rolls up/down on change.
  final int? rolling;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FrostedPill(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              maxLines: 1,
              style: const TextStyle(fontSize: 11.5, height: 1.2, color: AppColors.textPrimary)),
          if (rolling != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$emoji ', style: const TextStyle(fontSize: 15, height: 1.25)),
                RollingNumber(
                  value: rolling!,
                  style: const TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w800),
                ),
              ],
            )
          else
            Text('$emoji $value',
                style: const TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w800)),
        ],
      ),
      ),
    );
  }
}

class _ProButton extends StatelessWidget {
  const _ProButton({required this.isPro, required this.label, required this.onTap});

  final bool isPro;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.proYellow,
          borderRadius: BorderRadius.circular(23),
          boxShadow: [
            BoxShadow(color: AppColors.proYellow.withValues(alpha: 0.35), blurRadius: 14),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
