import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/haptics.dart';
import '../../core/theme/app_colors.dart';
import '../../data/story_markup.dart';

/// Renders story paragraphs with colored, tappable highlights
/// (score = gold, time = orange, name = sport color, record = purple).
class HighlightedText extends StatelessWidget {
  const HighlightedText(this.source, {super.key, required this.nameColor, this.style});

  final String source;
  final Color nameColor;
  final TextStyle? style;

  static const recordColor = Color(0xFFBF5AF2);

  Color colorFor(HighlightKind k) => switch (k) {
        HighlightKind.score => AppColors.goldLight,
        HighlightKind.time => AppColors.warning,
        HighlightKind.name => nameColor,
        HighlightKind.record => recordColor,
      };

  @override
  Widget build(BuildContext context) {
    final base = style ??
        const TextStyle(fontSize: 19, height: 1.55, color: AppColors.textPrimary);
    final segments = parseStoryMarkup(source);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          for (final s in segments)
            switch (s) {
              PlainSegment(:final text) => TextSpan(text: text),
              HighlightSegment(:final kind, :final text, :final note) => WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: _Highlight(
                    text: text,
                    note: note,
                    color: colorFor(kind),
                    style: base,
                  ),
                ),
            },
        ],
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.text, required this.note, required this.color, required this.style});

  final String text;
  final String? note;
  final Color color;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(7),
        border: Border(bottom: BorderSide(color: color.withValues(alpha: 0.8), width: 2)),
      ),
      child: Text(text, style: style.copyWith(color: color, fontWeight: FontWeight.w800)),
    );
    if (note == null) return chip;
    return Builder(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final c = Fx.centerOfContext(context);
          if (c != null) HighlightTip.show(context, c, note!, color);
        },
        child: chip,
      ),
    );
  }
}

/// Small speech bubble above a tapped highlight (auto-dismiss).
abstract final class HighlightTip {
  static OverlayEntry? _active;
  static Timer? _timer;

  static void show(BuildContext context, Offset anchor, String text, Color color) {
    _active?.remove();
    _timer?.cancel();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    Haptics.selection();
    final width = MediaQuery.sizeOf(context).width;
    late final OverlayEntry entry;
    void close() {
      if (_active == entry) {
        entry.remove();
        _active = null;
      }
    }

    entry = OverlayEntry(
      builder: (_) => Stack(
        children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: close)),
          Positioned(
            left: (anchor.dx - 130).clamp(12.0, width - 272),
            top: anchor.dy - 74,
            width: 260,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              builder: (_, t, child) => Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
              ),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xF2242428),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withValues(alpha: 0.7)),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16)],
                  ),
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.3)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    _active = entry;
    Fx.insert(overlay, entry);
    _timer = Timer(const Duration(milliseconds: 2600), close);
  }
}
