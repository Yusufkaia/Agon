import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../fx/fx.dart';
import '../haptics.dart';
import '../theme/app_colors.dart';

/// iOS Dynamic Island / Apple Banner style notifications and Center HUDs.
///
/// Replaces generic Android SnackBars with spring-physics, frosted glass,
/// haptic-synced banners and modal feedback HUDs.
abstract final class AppToast {
  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  /// Shows a Dynamic Island style pill banner at the top of the screen.
  static void show(
    BuildContext context,
    String message, {
    IconData icon = Icons.info_outline_rounded,
    Color color = AppColors.goldLight,
    Duration duration = const Duration(milliseconds: 2800),
    bool isError = false,
  }) {
    if (isError) {
      Haptics.heavy();
    } else {
      Haptics.light();
    }

    _activeEntry?.remove();
    _activeEntry = null;
    _dismissTimer?.cancel();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _ToastPill(
        message: message,
        icon: icon,
        accentColor: color,
        onDismiss: () {
          if (_activeEntry == entry) {
            entry.remove();
            _activeEntry = null;
            _dismissTimer?.cancel();
          }
        },
      ),
    );

    _activeEntry = entry;
    Fx.insert(overlay, entry);

    _dismissTimer = Timer(duration, () {
      if (_activeEntry == entry) {
        entry.remove();
        _activeEntry = null;
      }
    });
  }

  /// Convenience for success banners (green accent + check icon).
  static void success(
    BuildContext context,
    String message, {
    IconData icon = Icons.check_circle_rounded,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    show(
      context,
      message,
      icon: icon,
      color: AppColors.success,
      duration: duration,
    );
  }

  /// Convenience for error / warning banners (red accent + alert icon).
  static void error(
    BuildContext context,
    String message, {
    IconData icon = Icons.error_outline_rounded,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    show(
      context,
      message,
      icon: icon,
      color: AppColors.danger,
      duration: duration,
      isError: true,
    );
  }

  /// Convenience for warning banners (orange accent).
  static void warning(
    BuildContext context,
    String message, {
    IconData icon = Icons.warning_amber_rounded,
    Duration duration = const Duration(milliseconds: 3000),
  }) {
    show(
      context,
      message,
      icon: icon,
      color: AppColors.warning,
      duration: duration,
    );
  }
}

/// Center Apple-style HUD (square frosted tile with spring pulse).
abstract final class AppHud {
  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void show(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color color = AppColors.goldLight,
    Duration duration = const Duration(milliseconds: 1800),
  }) {
    Haptics.medium();

    _activeEntry?.remove();
    _activeEntry = null;
    _dismissTimer?.cancel();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _CenterHudWidget(
        icon: icon,
        label: label,
        color: color,
        onDismiss: () {
          if (_activeEntry == entry) {
            entry.remove();
            _activeEntry = null;
          }
        },
      ),
    );

    _activeEntry = entry;
    Fx.insert(overlay, entry);

    _dismissTimer = Timer(duration, () {
      if (_activeEntry == entry) {
        entry.remove();
        _activeEntry = null;
      }
    });
  }
}

// ---------------------------------------------------------------- Toast UI

class _ToastPill extends StatefulWidget {
  const _ToastPill({
    required this.message,
    required this.icon,
    required this.accentColor,
    required this.onDismiss,
  });

  final String message;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onDismiss;

  @override
  State<_ToastPill> createState() => _ToastPillState();
}

class _ToastPillState extends State<_ToastPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _slide;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  double _dragOffset = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
      reverseDuration: const Duration(milliseconds: 250),
    );

    _slide = Tween<double>(begin: -1.0, end: 0.0).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeInQuad),
    );
    _scale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeOutBack),
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _anim, curve: const Interval(0.0, 0.6, curve: Curves.easeOut)),
    );

    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    await _anim.reverse();
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    return Positioned(
      top: top + 10 + _dragOffset,
      left: 18,
      right: 18,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, child) {
          return Opacity(
            opacity: _opacity.value,
            child: Transform.translate(
              offset: Offset(0, _slide.value * 50),
              child: Transform.scale(
                scale: _scale.value,
                child: child,
              ),
            ),
          );
        },
        child: GestureDetector(
          onTap: _dismiss,
          onVerticalDragUpdate: (details) {
            if (details.primaryDelta != null && details.primaryDelta! < 0) {
              setState(() {
                _dragOffset += details.primaryDelta!;
              });
            }
          },
          onVerticalDragEnd: (details) {
            if (_dragOffset < -15 || (details.primaryVelocity ?? 0) < -200) {
              _dismiss();
            } else {
              setState(() => _dragOffset = 0);
            }
          },
          child: Material(
            type: MaterialType.transparency,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xE61A1A1E),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: widget.accentColor.withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: 0.12),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: widget.accentColor.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.icon,
                          size: 18,
                          color: widget.accentColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.message,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- HUD UI

class _CenterHudWidget extends StatefulWidget {
  const _CenterHudWidget({
    required this.icon,
    required this.label,
    required this.color,
    required this.onDismiss,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onDismiss;

  @override
  State<_CenterHudWidget> createState() => _CenterHudWidgetState();
}

class _CenterHudWidgetState extends State<_CenterHudWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      reverseDuration: const Duration(milliseconds: 250),
    );

    _scale = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(parent: _anim, curve: Curves.elasticOut),
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeOut),
    );

    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, child) {
          return Opacity(
            opacity: _opacity.value,
            child: Transform.scale(
              scale: _scale.value,
              child: child,
            ),
          );
        },
        child: Material(
          type: MaterialType.transparency,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
              child: Container(
                width: 140,
                height: 140,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xE61E1E24),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: widget.color.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.2),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      widget.icon,
                      size: 48,
                      color: widget.color,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
