import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../haptics.dart';
import '../l10n.dart';
import '../theme/app_colors.dart';
import 'app_toast.dart';

/// Multi-select sport toggles (min 1). Used by Arena and Guess settings.
class SportPicker extends StatelessWidget {
  const SportPicker({super.key, required this.selected, required this.onChanged});

  final Set<SportType> selected;
  final ValueChanged<Set<SportType>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      children: [
        for (final s in SportType.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SportRow(
              sport: s,
              label: s.label(l),
              on: selected.contains(s),
              onTap: () {
                final next = {...selected};
                if (next.contains(s)) {
                  if (next.length == 1) {
                    AppToast.warning(context, l.atLeastOneSport);
                    return;
                  }
                  next.remove(s);
                } else {
                  next.add(s);
                }
                Haptics.selection();
                onChanged(next);
              },
            ),
          ),
        if (selected.length < SportType.values.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onChanged(SportType.values.toSet()),
              icon: const Icon(Icons.done_all, color: AppColors.goldLight),
              label: Text(l.selectAll, style: const TextStyle(color: AppColors.goldLight)),
            ),
          ),
      ],
    );
  }
}

class _SportRow extends StatelessWidget {
  const _SportRow({required this.sport, required this.label, required this.on, required this.onTap});

  final SportType sport;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: on,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: on ? sport.color.withValues(alpha: 0.18) : AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? sport.color : AppColors.stroke, width: 1.4),
          ),
          child: Row(
            children: [
              Text(sport.emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: on ? AppColors.textPrimary : AppColors.textSecondary)),
              ),
              Icon(on ? Icons.check_circle : Icons.circle_outlined,
                  color: on ? sport.color : AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
