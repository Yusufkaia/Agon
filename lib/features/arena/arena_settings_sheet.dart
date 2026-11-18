import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/sport_picker.dart';
import '../../state/settings_state.dart';

/// Arena Ayarları: which sports appear on the journey, plus display options.
class ArenaSettingsSheet extends ConsumerWidget {
  const ArenaSettingsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const ArenaSettingsSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.arenaSettings,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Text(l.sportsSection,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(l.arenaSportsHint,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 12),
              SportPicker(selected: s.arenaSports, onChanged: ctrl.setArenaSports),
              const Divider(height: 28, color: AppColors.stroke),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: s.showCompletedChapters,
                activeTrackColor: AppColors.gold,
                onChanged: ctrl.setShowCompletedChapters,
                title: Text(l.showCompleted),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: s.haptics,
                activeTrackColor: AppColors.gold,
                onChanged: ctrl.setHaptics,
                title: Text(l.haptics),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
