import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/theme/app_colors.dart';
import '../../state/entitlements.dart';
import '../../state/player_state.dart';

/// Agon Pro paywall. Purchase is a stub until StoreKit/RevenueCat (Faz 4).
/// Perks mirror docs/pro-vs-free.md. No athlete photos here (image-plan § 2).
class PaywallSheet extends ConsumerWidget {
  const PaywallSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const PaywallSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final isPro = ref.watch(playerProvider.select((p) => p.isPro));
    final perks = [
      (Icons.headphones, l.perkAnalysis, l.perkAnalysisDesc),
      (Icons.add_comment_outlined, l.perkGuess, l.perkGuessDesc),
      (Icons.inventory_2_outlined, l.perkArchive, l.perkArchiveDesc),
      (Icons.all_inclusive, l.perkUnlimited, l.perkUnlimitedDesc),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.proYellow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(l.proBadge,
                  style: const TextStyle(
                      color: Colors.black, fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
            const SizedBox(height: 12),
            Text(l.paywallTitle,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            for (final (icon, title, sub) in perks)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.goldLight),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(sub,
                              style: const TextStyle(
                                  color: AppColors.textSecondary, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.proYellow,
                  foregroundColor: Colors.black,
                  textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                onPressed: () {
                  // TODO(faz4): StoreKit 2 / RevenueCat purchase flow.
                  ref.read(playerProvider.notifier).setPro(!isPro);
                  // The sheet is closing; play effects on the app's root context.
                  final root = Navigator.of(context, rootNavigator: true).context;
                  Navigator.pop(context);
                  if (!isPro) {
                    // Golden sweep across the app once Pro turns on.
                    ProWave.show(root);
                    AppToast.success(root, l.proActivated, icon: Icons.workspace_premium_rounded);
                  }
                },
                child: Text(isPro ? l.disablePro : l.tryPro),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                Entitlements.devUnlockAll ? l.devUnlockedNote : l.paywallNote,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
