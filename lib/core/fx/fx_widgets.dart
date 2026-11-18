import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'fx.dart';

/// Horizontal shake whenever [trigger] changes (wrong answers).
class ShakeX extends StatefulWidget {
  const ShakeX({super.key, required this.trigger, required this.child, this.amplitude = 10});

  final Object? trigger;
  final Widget child;
  final double amplitude;

  @override
  State<ShakeX> createState() => _ShakeXState();
}

class _ShakeXState extends State<ShakeX> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(ShakeX old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && widget.trigger != null && !Fx.reduced(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        final dx = math.sin(t * math.pi * 6) * widget.amplitude * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}

/// A rubber stamp slamming onto the card ("DOSYA ÇÖZÜLDÜ"): drops from
/// large & rotated, lands with a flash.
class StampIn extends StatefulWidget {
  const StampIn({super.key, required this.child, this.delay = const Duration(milliseconds: 150)});

  final Widget child;
  final Duration delay;

  @override
  State<StampIn> createState() => _StampInState();
}

class _StampInState extends State<StampIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Fx.reduced(context)) return Transform.rotate(angle: -0.12, child: widget.child);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInCubic.transform((_c.value / 0.6).clamp(0.0, 1.0));
        final settle = Curves.elasticOut.transform(((_c.value - 0.6) / 0.4).clamp(0.0, 1.0));
        final scale = _c.value < 0.6 ? 2.6 - 1.6 * t : 1.0 + 0.06 * (1 - settle);
        final flash = _c.value < 0.6 ? 0.0 : (1 - (_c.value - 0.6) / 0.4);
        return Opacity(
          opacity: (_c.value * 3).clamp(0.0, 1.0),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.12,
                child: Transform.scale(scale: scale, child: child),
              ),
              if (flash > 0)
                IgnorePointer(
                  child: Container(
                    width: 220,
                    height: 70,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(colors: [
                        Colors.white.withValues(alpha: 0.5 * flash),
                        Colors.transparent,
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Counter that rolls up/down when the value changes (stars, XP, keys).
class RollingNumber extends StatelessWidget {
  const RollingNumber({super.key, required this.value, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: Fx.reduced(context) ? Duration.zero : const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// Bounces + sparkles when [value] increases (streak flame "ignites").
class IgniteOnIncrease extends StatefulWidget {
  const IgniteOnIncrease({
    super.key,
    required this.value,
    required this.child,
    this.color = AppColors.warning,
  });

  final int value;
  final Widget child;
  final Color color;

  @override
  State<IgniteOnIncrease> createState() => _IgniteOnIncreaseState();
}

class _IgniteOnIncreaseState extends State<IgniteOnIncrease> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didUpdateWidget(IgniteOnIncrease old) {
    super.didUpdateWidget(old);
    if (widget.value > old.value && !Fx.reduced(context)) {
      // didUpdateWidget runs during build: measure + spawn after the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _c.forward(from: 0);
        final c = Fx.centerOfContext(context);
        if (c != null) FxBurst.at(context, c, color: widget.color, count: 16, radius: 44);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final s = 1 + 0.25 * math.sin(_c.value * math.pi);
        return Transform.scale(scale: s, child: child);
      },
    );
  }
}
