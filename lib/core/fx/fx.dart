import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../theme/app_colors.dart';

export 'fx_widgets.dart';
export 'trophy_overlay.dart';

/// Effect switches and shared helpers (docs/experience-plan.md D3).
///
/// Rules: one big effect at a time, ≤ 120 particles, everything removed
/// from the overlay when done, and simplified when iOS "Reduce Motion" or
/// Low Power Mode is on.
abstract final class Fx {
  static bool lowPower = false;
  static const _channel = MethodChannel('agon/device');

  /// Re-read Low Power Mode (startup + app resume).
  static Future<void> refreshLowPower() async {
    try {
      lowPower = await _channel.invokeMethod<bool>('isLowPowerMode') ?? false;
    } on MissingPluginException {
      lowPower = false;
    } on PlatformException {
      lowPower = false;
    }
  }

  static bool reduced(BuildContext context) =>
      lowPower || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// Global center of a widget, or null if it is not laid out.
  static Offset? centerOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  /// Inserts an overlay entry safely. Effects are often triggered from
  /// `didUpdateWidget` / provider listeners, i.e. while the tree is being
  /// built — inserting then throws "setState() or markNeedsBuild() called
  /// during build". In that phase the insert waits for the end of the frame.
  static void insert(OverlayState overlay, OverlayEntry entry) {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks || phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (overlay.mounted) overlay.insert(entry);
      });
    } else {
      overlay.insert(entry);
    }
  }

  static Offset? centerOfContext(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }
}

/// Anchors that rewards fly into (top bar / Arena header chips).
abstract final class FxTargets {
  static final keys = GlobalKey(debugLabel: 'fx-target-keys');
  static final stars = GlobalKey(debugLabel: 'fx-target-stars');
  static final streak = GlobalKey(debugLabel: 'fx-target-streak');
}

// ---------------------------------------------------------------- Burst

/// Radial sparkle burst + ring at a global position (~650 ms, ≤ 28 particles).
abstract final class FxBurst {
  static void at(
    BuildContext context,
    Offset globalPosition, {
    Color color = AppColors.goldLight,
    int count = 22,
    double radius = 80,
  }) {
    if (Fx.reduced(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _BurstView(
          center: globalPosition,
          color: color,
          count: math.min(count, 28),
          radius: radius,
          onDone: () => entry.remove(),
        ),
      ),
    );
    Fx.insert(overlay, entry);
  }
}

class _BurstView extends StatefulWidget {
  const _BurstView({
    required this.center,
    required this.color,
    required this.count,
    required this.radius,
    required this.onDone,
  });

  final Offset center;
  final Color color;
  final int count;
  final double radius;
  final VoidCallback onDone;

  @override
  State<_BurstView> createState() => _BurstViewState();
}

class _BurstViewState extends State<_BurstView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward().whenComplete(widget.onDone);
  late final List<(double angle, double dist, double size)> _p;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _p = List.generate(widget.count, (i) {
      final a = (i / widget.count) * math.pi * 2 + r.nextDouble() * 0.4;
      return (a, widget.radius * (0.55 + r.nextDouble() * 0.6), 2.0 + r.nextDouble() * 3.5);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _BurstPainter(_c, widget.center, widget.color, _p),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.anim, this.center, this.color, this.particles) : super(repaint: anim);

  final Animation<double> anim;
  final Offset center;
  final Color color;
  final List<(double, double, double)> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(anim.value);
    final fade = 1 - Curves.easeIn.transform(anim.value);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * fade
      ..color = color.withValues(alpha: 0.7 * fade);
    canvas.drawCircle(center, 18 + 46 * t, ring);
    final dot = Paint()..color = color.withValues(alpha: fade);
    for (final (a, d, s) in particles) {
      final p = center + Offset(math.cos(a), math.sin(a)) * d * t;
      canvas.drawCircle(p, s * (0.6 + 0.4 * fade), dot);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------- Fly

/// Icons fly along a curve into a target chip (keys, stars), then the
/// target sparkles. Falls back to a haptic only when effects are reduced.
abstract final class FxFly {
  static Future<void> to(
    BuildContext context, {
    required Offset from,
    required GlobalKey target,
    required Widget icon,
    int count = 1,
    Color color = AppColors.goldLight,
  }) async {
    final to = Fx.centerOf(target);
    if (to == null || Fx.reduced(context)) {
      Haptics.light();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final done = Completer<void>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _FlyView(
          from: from,
          to: to,
          icon: icon,
          count: count.clamp(1, 6),
          onDone: () {
            entry.remove();
            done.complete();
          },
        ),
      ),
    );
    Fx.insert(overlay, entry);
    await done.future;
    if (context.mounted) {
      Haptics.light();
      FxBurst.at(context, to, color: color, count: 14, radius: 40);
    }
  }
}

class _FlyView extends StatefulWidget {
  const _FlyView({
    required this.from,
    required this.to,
    required this.icon,
    required this.count,
    required this.onDone,
  });

  final Offset from;
  final Offset to;
  final Widget icon;
  final int count;
  final VoidCallback onDone;

  @override
  State<_FlyView> createState() => _FlyViewState();
}

class _FlyViewState extends State<_FlyView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 720 + widget.count * 70),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Offset _bezier(Offset a, Offset c, Offset b, double t) =>
      a * ((1 - t) * (1 - t)) + c * (2 * (1 - t) * t) + b * (t * t);

  @override
  Widget build(BuildContext context) {
    final mid = Offset(
      (widget.from.dx + widget.to.dx) / 2 + 60,
      math.min(widget.from.dy, widget.to.dy) - 80,
    );
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(
        children: [
          for (var i = 0; i < widget.count; i++)
            () {
              final start = i * 0.08;
              final t = ((_c.value - start) / (1 - start * 1)).clamp(0.0, 1.0);
              final e = Curves.easeInOutCubic.transform(t);
              final p = _bezier(widget.from, mid + Offset(i * 12.0, i * 8.0), widget.to, e);
              final scale = 1.25 - 0.6 * e;
              return Positioned(
                left: p.dx - 14,
                top: p.dy - 14,
                child: Opacity(
                  opacity: t == 0 ? 0 : 1,
                  child: Transform.scale(scale: scale, child: SizedBox(width: 28, height: 28, child: Center(child: widget.icon))),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Pro wave

/// A single golden sheen sweeping across the whole screen (Pro activated).
abstract final class ProWave {
  static void show(BuildContext context) {
    if (Fx.reduced(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(builder: (_) => IgnorePointer(child: _WaveView(onDone: () => entry.remove())));
    Fx.insert(overlay, entry);
  }
}

class _WaveView extends StatefulWidget {
  const _WaveView({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_WaveView> createState() => _WaveViewState();
}

class _WaveViewState extends State<_WaveView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final x = -1.6 + 3.2 * Curves.easeInOut.transform(_c.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(x - 0.6, -1),
              end: Alignment(x + 0.6, 1),
              colors: [
                Colors.transparent,
                AppColors.proYellow.withValues(alpha: 0.28),
                Colors.white.withValues(alpha: 0.35),
                AppColors.proYellow.withValues(alpha: 0.28),
                Colors.transparent,
              ],
              stops: const [0.0, 0.42, 0.5, 0.58, 1.0],
            ),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}
