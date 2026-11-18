import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../fx/fx.dart';
import '../haptics.dart';
import '../theme/app_colors.dart';

bool get _isTesting => Platform.environment.containsKey('FLUTTER_TEST');

/// Celebration particle effects, confetti bursts, expanding shockwaves,
/// and rotating god rays (Sunburst) for triumphs, level-ups, and correct answers.
abstract final class CelebrationOverlay {
  static OverlayEntry? _activeEntry;
  static Timer? _timer;

  /// Spawns a full-screen celebration confetti and particle burst.
  ///
  /// [origin] specifies where the burst emanates from (normalized -1..1 or absolute Offset).
  /// If null, emanates from screen center or top.
  static void show(
    BuildContext context, {
    Offset? origin,
    Duration duration = const Duration(milliseconds: 3200),
    bool heavyHaptics = true,
  }) {
    if (heavyHaptics) {
      Haptics.heavy();
      Future.delayed(const Duration(milliseconds: 120), () => Haptics.medium());
    }
    // Reduce Motion / Low Power: keep the haptic, skip the particles.
    if (Fx.reduced(context)) return;

    _activeEntry?.remove();
    _activeEntry = null;
    _timer?.cancel();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ConfettiBurstView(
        origin: origin,
        duration: duration,
        onComplete: () {
          if (_activeEntry == entry) {
            entry.remove();
            _activeEntry = null;
          }
        },
      ),
    );

    _activeEntry = entry;
    Fx.insert(overlay, entry);

    _timer = Timer(duration, () {
      if (_activeEntry == entry) {
        entry.remove();
        _activeEntry = null;
      }
    });
  }
}

// ---------------------------------------------------------------- Confetti Burst

class _ConfettiBurstView extends StatefulWidget {
  const _ConfettiBurstView({
    this.origin,
    required this.duration,
    required this.onComplete,
  });

  final Offset? origin;
  final Duration duration;
  final VoidCallback onComplete;

  @override
  State<_ConfettiBurstView> createState() => _ConfettiBurstViewState();
}

class _ConfettiBurstViewState extends State<_ConfettiBurstView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final List<_Particle> _particles = [];
  final math.Random _rng = math.Random();

  static const _palette = [
    AppColors.gold,
    AppColors.goldLight,
    AppColors.proYellow,
    Color(0xFFFFFFFF),
    Color(0xFF2E9E4F), // football green
    Color(0xFFE0732C), // basketball orange
    Color(0xFFD7263D), // F1 red
    Color(0xFF3A8DDE), // volleyball blue
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..addListener(() => setState(() {}))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          widget.onComplete();
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _spawnParticles();
      _ctrl.forward();
    });
  }

  void _spawnParticles() {
    final size = MediaQuery.sizeOf(context);
    final center = widget.origin ?? Offset(size.width / 2, size.height * 0.42);

    const count = 75;
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * 2 * math.pi;
      // High initial burst speed outwards and slightly upwards
      final speed = _rng.nextDouble() * 550 + 250;
      final vx = math.cos(angle) * speed;
      final vy = math.sin(angle) * speed - 180; // bias upwards

      _particles.add(
        _Particle(
          x: center.dx,
          y: center.dy,
          vx: vx,
          vy: vy,
          color: _palette[_rng.nextInt(_palette.length)],
          size: _rng.nextDouble() * 10 + 6,
          rotation: _rng.nextDouble() * 2 * math.pi,
          rotSpeed: (_rng.nextDouble() - 0.5) * 14,
          shape: _ParticleShape.values[_rng.nextInt(_ParticleShape.values.length)],
          drag: _rng.nextDouble() * 0.04 + 0.94,
        ),
      );
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _ctrl.value;
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _ParticlePainter(particles: _particles, progress: t),
      ),
    );
  }
}

enum _ParticleShape { ribbon, star, dot }

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.size,
    required this.rotation,
    required this.rotSpeed,
    required this.shape,
    required this.drag,
  });

  double x;
  double y;
  double vx;
  double vy;
  final Color color;
  final double size;
  double rotation;
  final double rotSpeed;
  final _ParticleShape shape;
  final double drag;
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter({required this.particles, required this.progress});

  final List<_Particle> particles;
  final double progress;

  static const gravity = 620.0; // Gravity acceleration

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;

    final dt = 0.016; // approximate frame step
    final fadeOut = (1.0 - progress).clamp(0.0, 1.0);

    for (final p in particles) {
      // Update physics
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += gravity * dt;
      p.vx *= p.drag;
      p.rotation += p.rotSpeed * dt;

      final paint = Paint()
        ..color = p.color.withValues(alpha: fadeOut)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rotation);

      switch (p.shape) {
        case _ParticleShape.ribbon:
          // 3D rotation flip simulation
          final flip = math.cos(p.rotation * 1.5).abs();
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * flip,
                height: p.size * 1.6,
              ),
              const Radius.circular(2),
            ),
            paint,
          );
        case _ParticleShape.star:
          _drawStar(canvas, p.size * 0.7, paint);
        case _ParticleShape.dot:
          canvas.drawCircle(Offset.zero, p.size * 0.45, paint);
      }

      canvas.restore();
    }
  }

  void _drawStar(Canvas canvas, double r, Paint paint) {
    final path = Path();
    const points = 5;
    final innerR = r * 0.45;
    for (var i = 0; i < points * 2; i++) {
      final radius = i.isEven ? r : innerR;
      final angle = (i * math.pi / points) - (math.pi / 2);
      final x = radius * math.cos(angle);
      final y = radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) => true;
}

// ---------------------------------------------------------------- Sunburst (God Rays)

/// Rotating cinematic golden rays, used behind trophies or level milestones.
class SunburstRays extends StatefulWidget {
  const SunburstRays({
    super.key,
    this.size = 280,
    this.color = AppColors.gold,
    this.rayCount = 14,
  });

  final double size;
  final Color color;
  final int rayCount;

  @override
  State<SunburstRays> createState() => _SunburstRaysState();
}

class _SunburstRaysState extends State<SunburstRays>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isTesting || Fx.reduced(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat();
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
        return Transform.rotate(
          angle: _anim.value * 2 * math.pi,
          child: CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _SunburstPainter(
              color: widget.color,
              rayCount: widget.rayCount,
            ),
          ),
        );
      },
    );
  }
}

class _SunburstPainter extends CustomPainter {
  _SunburstPainter({required this.color, required this.rayCount});

  final Color color;
  final int rayCount;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final angleStep = (2 * math.pi) / rayCount;

    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.35),
          color.withValues(alpha: 0.12),
          Colors.transparent,
        ],
        stops: const [0.0, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    for (var i = 0; i < rayCount; i += 2) {
      final startAngle = i * angleStep;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          angleStep,
          false,
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter oldDelegate) => false;
}

// ---------------------------------------------------------------- Shockwave Ring

/// Expanding neon shockwave ring when an option or node is confirmed.
class ShockwaveRing extends StatefulWidget {
  const ShockwaveRing({
    super.key,
    required this.child,
    this.color = AppColors.success,
    this.active = false,
  });

  final Widget child;
  final Color color;
  final bool active;

  @override
  State<ShockwaveRing> createState() => _ShockwaveRingState();
}

class _ShockwaveRingState extends State<ShockwaveRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    if (widget.active) _anim.forward(from: 0.0);
  }

  @override
  void didUpdateWidget(covariant ShockwaveRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _anim.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            if (_anim.value == 0.0 || _anim.value == 1.0) {
              return const SizedBox.shrink();
            }
            final scale = 1.0 + (_anim.value * 0.45);
            final opacity = (1.0 - _anim.value).clamp(0.0, 1.0);
            return Positioned.fill(
              child: Transform.scale(
                scale: scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: widget.color.withValues(alpha: opacity * 0.8),
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.color.withValues(alpha: opacity * 0.45),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        widget.child,
      ],
    );
  }
}
