import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scene/scene_background.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/tactic_background.dart';
import '../../data/models.dart';
import '../../state/settings_state.dart';
import '../arena/arena_settings_sheet.dart';
import '../guess/guess_settings_sheet.dart';
import 'image_credits_screen.dart';

/// App-wide settings (Profile → ⚙).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(title.toUpperCase(),
              style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1)),
        );

    Widget card(List<Widget> children) => Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.stroke),
          ),
          child: Column(children: children),
        );

    return Scaffold(
      appBar: AppBar(backgroundColor: AppColors.background, title: Text(l.settingsTitle)),
      body: TacticBackground(
        set: FigureSet.medals,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            section(l.language),
            card([
              for (final loc in supportedLocales)
                ListTile(
                  title: Text(languageNames[loc.languageCode]!),
                  trailing: s.locale.languageCode == loc.languageCode
                      ? const Icon(Icons.check_circle, color: AppColors.gold)
                      : const Icon(Icons.circle_outlined, color: AppColors.textMuted),
                  onTap: () => ctrl.setLocale(loc),
                ),
            ]),
            section(l.sportsSection),
            card([
              ListTile(
                leading: const Icon(Icons.stadium_outlined, color: AppColors.goldLight),
                title: Text(l.arenaSettings),
                subtitle: Text(SportType.values.where(s.arenaSports.contains).map((x) => x.emoji).join(" ")),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => ArenaSettingsSheet.show(context),
              ),
              ListTile(
                leading: const Icon(Icons.record_voice_over_outlined, color: AppColors.goldLight),
                title: Text(l.guessSettings),
                subtitle: Text(SportType.values.where(s.guessSports.contains).map((x) => x.emoji).join(" ")),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => GuessSettingsSheet.show(context),
              ),
            ]),
            section(l.settingsTitle),
            card([
              SwitchListTile.adaptive(
                value: s.haptics,
                activeTrackColor: AppColors.gold,
                onChanged: ctrl.setHaptics,
                title: Text(l.haptics),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.goldLight),
                title: Text(l.imageCredits),
                subtitle: Text(l.imageCreditsSubtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  IosUi.page(const ImageCreditsScreen()),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
