import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scene/scene_background.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/layout.dart';
import '../../data/models.dart';
import '../../state/player_state.dart';
import '../pro/paywall_sheet.dart';
import '../settings/settings_screen.dart';

/// Player card, progression stats and favourite sports.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(playerProvider);
    final l = context.l10n;
    final pad = Chrome.contentPadding(context);

    return ScrollScene(
      // Jerseys → medals → stat charts as you scroll (D2).
      resolve: SceneResolvers.cycle(const [
        FigureSet.jerseys,
        FigureSet.medals,
        FigureSet.charts,
      ], every: 480),
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: pad,
        children: [
          Row(
            children: [
              Text(l.tabProfile, style: AppText.largeTitle),
              const Spacer(),
              GestureDetector(
                onTap: () =>
                    Navigator.of(context)
                        .push(IosUi.page(const SettingsScreen())),
                child: Semantics(
                  button: true,
                  label: l.settingsTitle,
                  child: const CircleAvatar(
                    radius: 19,
                    backgroundColor: AppColors.surface,
                    child: Icon(
                      Icons.settings_outlined,
                      color: AppColors.textPrimary,
                      size: 21,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Text(
                  l.levelShort(p.level),
                  style: const TextStyle(
                    color: AppColors.goldLight,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _IdentityCard(p: p),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => PaywallSheet.show(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.gold, width: 1.4),
              ),
              child: Row(
                children: [
                  const Text('🎁', style: TextStyle(fontSize: 34)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.giftTitle,
                          style: const TextStyle(
                            color: AppColors.goldLight,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                        Text(
                          l.giftSubtitle,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(l.progressTitle, style: AppText.section),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.75,
            padding: EdgeInsets.zero,
            children: [
              _StatCard(
                l.statCorrect,
                '${p.correctAnswers}',
                Icons.track_changes,
                const Color(0xFFFFC53D),
              ),
              _StatCard(
                l.statLongest,
                '${p.longestStreak}',
                Icons.local_fire_department,
                const Color(0xFFFF6B2C),
              ),
              _StatCard(
                l.statEvents,
                '${p.solvedEvents}',
                Icons.fact_check_outlined,
                const Color(0xFF8FB4FF),
              ),
              _StatCard(
                l.statPurchases,
                '${p.purchasedCount}',
                Icons.inventory_2,
                const Color(0xFFD9A066),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(l.favouriteSports, style: AppText.section),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in SportType.values)
                GestureDetector(
                  onTap: () =>
                      ref.read(playerProvider.notifier).toggleFavourite(s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: p.favouriteSports.contains(s)
                          ? AppColors.gold.withValues(alpha: 0.22)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: p.favouriteSports.contains(s)
                            ? AppColors.gold
                            : AppColors.stroke,
                      ),
                    ),
                    child: Text(
                      '${s.label(l)} ${s.emoji}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.p});
  final PlayerState p;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceHigh,
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            child: const Icon(
              Icons.person,
              size: 52,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.username,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  l.streakDays(p.streak),
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: LinearProgressIndicator(
                        value: p.levelXp / PlayerState.xpPerLevel,
                        minHeight: 22,
                        backgroundColor: AppColors.background,
                        color: AppColors.goldDark,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Text(
                        l.levelXp(p.level, p.levelXp, PlayerState.xpPerLevel),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.stroke),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => AppToast.show(
              context,
              l.accountSoon,
              icon: Icons.person_add_outlined,
              color: AppColors.goldLight,
            ),
            child: Text(
              l.createAccount,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.15),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.label, this.value, this.icon, this.iconColor);
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Icon(icon, size: 38, color: iconColor),
        ],
      ),
    );
  }
}
