import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';

import '../fx/fx.dart';
import '../theme/app_colors.dart';

bool get _isTesting => Platform.environment.containsKey('FLUTTER_TEST');

/// Metallic light sheen animation (shimmer/glimmer) across cards, badges and buttons.
class ShimmerGlow extends StatefulWidget {
  const ShimmerGlow({
    super.key,
    required this.child,
    this.color = AppColors.goldLight,
    this.duration = const Duration(milliseconds: 2600),
    this.pause = const Duration(milliseconds: 1400),
    this.enabled = true,
  });

  final Widget child;
  final Color color;
  final Duration duration;
  final Duration pause;
  final bool enabled;

  @override
  State<ShimmerGlow> createState() => _ShimmerGlowState();
}

class _ShimmerGlowState extends State<ShimmerGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: widget.duration);
    if (widget.enabled) _startLoop();
  }

  void _startLoop() async {
    if (_isTesting) return;
    while (mounted && widget.enabled) {
      // Reduce Motion / Low Power: no sheen loop (D3/D5).
      if (!mounted || Fx.reduced(context)) {
        _anim.value = 0;
        return;
      }
      await _anim.forward(from: 0.0);
      if (!mounted) break;
      await Future.delayed(widget.pause);
    }
  }

  @override
  void didUpdateWidget(covariant ShimmerGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _startLoop();
    } else if (!widget.enabled && oldWidget.enabled) {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final v = _anim.value;
        // Sweep from -1.0 to 2.0
        final start = -1.0 + (v * 3.0);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.transparent,
                widget.color.withValues(alpha: 0.45),
                widget.color.withValues(alpha: 0.85),
                widget.color.withValues(alpha: 0.45),
                Colors.transparent,
              ],
              stops: [
                (start - 0.25).clamp(0.0, 1.0),
                (start - 0.1).clamp(0.0, 1.0),
                start.clamp(0.0, 1.0),
                (start + 0.1).clamp(0.0, 1.0),
                (start + 0.25).clamp(0.0, 1.0),
              ],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Breathing / pulsing glow ring around active or highlighted nodes.
class PulsingGlow extends StatefulWidget {
  const PulsingGlow({
    super.key,
    required this.child,
    this.color = AppColors.gold,
    this.duration = const Duration(milliseconds: 2000),
    this.radius = 24.0,
    this.blurRadius = 22.0,
  });

  final Widget child;
  final Color color;
  final Duration duration;
  final double radius;
  final double blurRadius;

  @override
  State<PulsingGlow> createState() => _PulsingGlowState();
}

class _PulsingGlowState extends State<PulsingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Breathe only when motion is allowed; a stopped controller schedules no frames.
    if (_isTesting || Fx.reduced(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final t = CurvedAnimation(parent: _anim, curve: Curves.easeInOut).value;
        final spread = 1.0 + (t * 4.0);
        final opacity = 0.25 + (t * 0.45);

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: opacity),
                blurRadius: widget.blurRadius + (t * 10),
                spreadRadius: spread,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
