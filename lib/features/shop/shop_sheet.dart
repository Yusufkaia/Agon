import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../state/player_state.dart';

/// Star economy: opened from the ⭐ chip, not from the tab bar.
class ShopSheet extends ConsumerWidget {
  const ShopSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const ShopSheet(),
      );

  static const _icons = {
    ShopItem.streakFreeze: Icons.ac_unit,
    ShopItem.streakRepair: Icons.build_circle_outlined,
    ShopItem.doubleXp: Icons.bolt,
    ShopItem.fiftyFifty: Icons.filter_2,
    ShopItem.skip: Icons.fast_forward_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider);
    final l = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(l.shopTitle,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('⭐ ${p.stars}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            Text(l.shopSubtitle, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            for (final item in ShopItem.values)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.gold.withValues(alpha: 0.15),
                      child: Icon(_icons[item], color: AppColors.goldLight),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.title(l)}'
                            '${(p.inventory[item] ?? 0) > 0 ? '  ×${p.inventory[item]}' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                          Text(item.description(l),
                              style: const TextStyle(
                                  color: AppColors.textSecondary, fontSize: 13)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: AppColors.surface,
                      ),
                      onPressed: p.stars >= item.price
                          ? () {
                              if (ref.read(playerProvider.notifier).buy(item)) {
                                Haptics.medium();
                              }
                            }
                          : null,
                      child: Text('⭐ ${item.price}'),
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
