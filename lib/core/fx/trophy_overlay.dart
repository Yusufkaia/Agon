import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../theme/app_colors.dart';
import '../widgets/celebration.dart';
import 'fx.dart';

/// Full-screen moment: chapter / season trophy, level up.
/// Dim backdrop + rotating rays + the icon springing in + confetti.
/// Tap anywhere (or wait) to dismiss. Simplified when effects are reduced.
abstract final class TrophyOverlay {
  static OverlayEntry? _active;
  static Future<void> _queue = Future.value();

  /// Queued: a level-up right after a chapter trophy waits its turn.
  static Future<void> show(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Color color = AppColors.goldLight,
    Duration autoDismiss = const Duration(milliseconds: 2800),
  }) {
    final next = _queue.then((_) {
      if (!context.mounted) return Future<void>.value();
      return _present(context,
          icon: icon, title: title, subtitle: subtitle, color: color, autoDismiss: autoDismiss);
    });
    _queue = next.catchError((_) {});
    return next;
  }

  static Future<void> _present(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Color color = AppColors.goldLight,
    Duration autoDismiss = const Duration(milliseconds: 2800),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return Future.value();
    final reduced = Fx.reduced(context);
    final done = Completer<void>();
    late final OverlayEntry entry;
    void close() {
      if (_active == entry) {
        entry.remove();
        _active = null;
      }
      if (!done.isCompleted) done.complete();
    }

    entry = OverlayEntry(
      builder: (_) => _TrophyView(
        icon: icon,
        title: title,
        subtitle: subtitle,
        color: color,
        reduced: reduced,
        onClose: close,
      ),
    );
    _active = entry;
    Fx.insert(overlay, entry);
    Haptics.heavy();
    if (!reduced) CelebrationOverlay.show(context, heavyHaptics: false);
    Timer(autoDismiss, close);
    return done.future;
  }
}

class _TrophyView extends StatefulWidget {
  const _TrophyView({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.reduced,
    required this.onClose,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final bool reduced;
  final VoidCallback onClose;

  @override
  State<_TrophyView> createState() => _TrophyViewState();
}

class _TrophyViewState extends State<_TrophyView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onClose,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final fade = Curves.easeOut.transform((_c.value * 2).clamp(0.0, 1.0));
          final pop = widget.reduced ? 1.0 : Curves.elasticOut.transform(_c.value);
          return ColoredBox(
            color: Colors.black.withValues(alpha: 0.62 * fade),
            child: Center(
              child: Opacity(
                opacity: fade,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 260,
                      height: 260,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!widget.reduced)
                            RepaintBoundary(
                              child: SunburstRays(size: 260, color: widget.color, rayCount: 18),
                            ),
                          Transform.scale(
                            scale: pop,
                            child: Icon(widget.icon, size: 120, color: widget.color, shadows: [
                              Shadow(color: widget.color.withValues(alpha: 0.7), blurRadius: 30),
                            ]),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: widget.color,
                        letterSpacing: 0.5,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          widget.subtitle!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
