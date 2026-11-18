import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/sport_picker.dart';
import '../../data/models.dart';
import '../../state/settings_state.dart';
import 'guess_controller.dart';

/// Tahmin Ayarları (on the Guess screen): which sports mystery athletes are
/// drawn from. One or many; athletes are picked at random.
class GuessSettingsSheet extends ConsumerStatefulWidget {
  const GuessSettingsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const GuessSettingsSheet(),
      );

  @override
  ConsumerState<GuessSettingsSheet> createState() => _GuessSettingsSheetState();
}

class _GuessSettingsSheetState extends ConsumerState<GuessSettingsSheet> {
  late Set<SportType> _selected = ref.read(settingsProvider).guessSports;
  bool _saving = false;

  Future<void> _save() async {
    final l = context.l10n;
    final navigator = Navigator.of(context);
    final unchanged = _selected.length == ref.read(settingsProvider).guessSports.length &&
        _selected.containsAll(ref.read(settingsProvider).guessSports);
    if (unchanged) {
      navigator.pop();
      return;
    }
    setState(() => _saving = true);
    final now = await ref.read(guessProvider.notifier).updateSports(_selected);
    final message = now ? l.guessAppliedNow : l.guessAppliesNext;
    if (!mounted) return;
    AppToast.success(context, message);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.guessSettings,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(l.guessSportsHint,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 14),
              SportPicker(
                selected: _selected,
                onChanged: (s) => setState(() => _selected = s),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.proYellow,
                    foregroundColor: Colors.black,
                    textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(l.save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
