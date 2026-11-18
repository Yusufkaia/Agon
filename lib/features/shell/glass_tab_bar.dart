import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/liquid_glass.dart';

class _TabSpec {
  const _TabSpec(this.icon);
  final Widget Function(Color color) icon;
}

/// Floating 4-tab bar on native Liquid Glass with a sliding highlight.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static final _tabs = <_TabSpec>[
    _TabSpec((c) => CustomPaint(size: const Size(30, 22), painter: _PitchIcon(c))),
    _TabSpec((c) => Icon(Icons.quiz_outlined, color: c, size: 27)),
    _TabSpec((c) => Icon(Icons.record_voice_over_outlined, color: c, size: 27)),
    _TabSpec((c) => CustomPaint(size: const Size(28, 26), painter: _JerseyIcon(c))),
  ];

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = [l.tabArena, l.tabTrivia, l.tabGuess, l.tabProfile];
    return SizedBox(
      height: Chrome.tabBarHeight,
      child: LiquidGlass(
        borderRadius: 30,
        tintAlpha: 0.25,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = (constraints.maxWidth - 12) / _tabs.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  left: 6 + w * index,
                  top: 6,
                  bottom: 6,
                  width: w,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.15),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      for (var i = 0; i < _tabs.length; i++)
                        Expanded(
                          child: _TabButton(
                            spec: _tabs[i],
                            label: labels[i],
                            selected: i == index,
                            onTap: () => onSelect(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.spec,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final _TabSpec spec;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF111114) : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: color),
          duration: const Duration(milliseconds: 220),
          builder: (context, c, _) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 28, child: Center(child: spec.icon(c!))),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: c,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Football pitch outline.
class _PitchIcon extends CustomPainter {
  _PitchIcon(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(3));
    canvas.drawRRect(r, p);
    canvas.drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, s.height), p);
    canvas.drawCircle(s.center(Offset.zero), s.height * 0.2, p);
    final boxH = s.height * 0.5;
    canvas.drawRect(Rect.fromLTWH(0, (s.height - boxH) / 2, s.width * 0.14, boxH), p);
    canvas.drawRect(
      Rect.fromLTWH(s.width * 0.86, (s.height - boxH) / 2, s.width * 0.14, boxH),
      p,
    );
  }

  @override
  bool shouldRepaint(_PitchIcon old) => old.color != color;
}

/// Jersey silhouette.
class _JerseyIcon extends CustomPainter {
  _JerseyIcon(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final path = Path()
      ..moveTo(w * 0.36, 0)
      ..quadraticBezierTo(w * 0.5, h * 0.14, w * 0.64, 0)
      ..lineTo(w * 0.86, h * 0.08)
      ..lineTo(w, h * 0.34)
      ..lineTo(w * 0.82, h * 0.44)
      ..lineTo(w * 0.8, h)
      ..lineTo(w * 0.2, h)
      ..lineTo(w * 0.18, h * 0.44)
      ..lineTo(0, h * 0.34)
      ..lineTo(w * 0.14, h * 0.08)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(Offset(w * 0.5, h * 0.52), w * 0.1, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_JerseyIcon old) => old.color != color;
}
