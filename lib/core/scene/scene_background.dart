import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../theme/app_colors.dart';

/// Themed figure sets drawn faintly behind content (docs/experience-plan.md D2).
enum FigureSet {
  football([Icons.sports_soccer, Icons.sports, Icons.flag_outlined, Icons.stadium_outlined, Icons.timer_outlined], FigureMotif.pitch),
  basketball([Icons.sports_basketball, Icons.scoreboard_outlined, Icons.timer_outlined, Icons.sports], FigureMotif.court),
  formula1([Icons.sports_score, Icons.sports_motorsports, Icons.traffic_outlined, Icons.speed, Icons.tire_repair], FigureMotif.track),
  tennis([Icons.sports_tennis, Icons.scoreboard_outlined, Icons.emoji_events_outlined, Icons.timer_outlined], FigureMotif.tennis),
  volleyball([Icons.sports_volleyball, Icons.front_hand_outlined, Icons.back_hand_outlined, Icons.sports], FigureMotif.net),
  trophy([Icons.emoji_events_outlined, Icons.military_tech_outlined, Icons.star_border_rounded, Icons.workspace_premium_outlined], FigureMotif.stars),
  trivia([Icons.help_outline_rounded, Icons.timer_outlined, Icons.quiz_outlined, Icons.lightbulb_outline], FigureMotif.grid),
  scoreboard([Icons.scoreboard_outlined, Icons.emoji_events_outlined, Icons.leaderboard_outlined, Icons.timer_outlined], FigureMotif.grid),
  answerCards([Icons.check_circle_outline, Icons.cancel_outlined, Icons.help_outline_rounded, Icons.bolt_outlined], FigureMotif.cards),
  reporter([Icons.mic_none_rounded, Icons.edit_note_rounded, Icons.headphones_outlined, Icons.record_voice_over_outlined], FigureMotif.lines),
  investigation([Icons.search_rounded, Icons.folder_open_rounded, Icons.fingerprint_rounded, Icons.push_pin_outlined], FigureMotif.lines),
  media([Icons.camera_alt_outlined, Icons.movie_outlined, Icons.flash_on_rounded, Icons.photo_outlined], FigureMotif.lines),
  jerseys([Icons.checkroom_rounded, Icons.person_outline_rounded, Icons.sports, Icons.shield_outlined], FigureMotif.hex),
  medals([Icons.military_tech_outlined, Icons.workspace_premium_outlined, Icons.emoji_events_outlined, Icons.star_border_rounded], FigureMotif.stars),
  charts([Icons.bar_chart_rounded, Icons.show_chart_rounded, Icons.pie_chart_outline_rounded, Icons.leaderboard_outlined], FigureMotif.hex),
  // AI Analiz: camera, body pose, angles, timeline.
  analysis([Icons.videocam_outlined, Icons.accessibility_new_rounded, Icons.straighten_rounded, Icons.timeline_rounded], FigureMotif.grid);

  const FigureSet(this.glyphs, this.motif);
  final List<IconData> glyphs;
  final FigureMotif motif;

  static FigureSet forSport(SportType s) => switch (s) {
        SportType.football => football,
        SportType.basketball => basketball,
        SportType.formula1 => formula1,
        SportType.tennis => tennis,
        SportType.volleyball => volleyball,
      };
}

/// Faint line art drawn under the figures of a set.
enum FigureMotif { pitch, court, track, tennis, net, stars, grid, cards, lines, hex }

/// What to draw for a given scroll position.
class SceneFrame {
  const SceneFrame(this.a, {this.b, this.t = 0, this.tint});
  final FigureSet a;
  final FigureSet? b;

  /// 0 → only [a], 1 → only [b].
  final double t;
  final Color? tint;
}

typedef SceneResolver = SceneFrame Function(double pixels, double viewport);

abstract final class SceneResolvers {
  static SceneResolver fixed(FigureSet set, {Color? tint}) =>
      (_, _) => SceneFrame(set, tint: tint);

  /// Cycles through [sets] every [every] px of scroll with a soft crossfade.
  static SceneResolver cycle(List<FigureSet> sets, {double every = 640, Color? tint}) {
    return (pixels, _) {
      final p = math.max(0.0, pixels) / every;
      final i = p.floor();
      final frac = p - i;
      const blend = 0.3; // last 30% of each band crossfades into the next
      final t = frac < 1 - blend ? 0.0 : (frac - (1 - blend)) / blend;
      return SceneFrame(sets[i % sets.length], b: sets[(i + 1) % sets.length], t: t, tint: tint);
    };
  }
}

/// Dark tactic-board background with themed figures that drift (parallax)
/// and change as you scroll. GPU-light: figure tiles are recorded once into
/// a [ui.Picture] and only translated / faded per frame.
class SceneBackground extends StatelessWidget {
  const SceneBackground({
    super.key,
    required this.resolve,
    this.controller,
    this.reverse = false,
    this.parallax = 0.35,
    this.child,
  });

  final SceneResolver resolve;
  final ScrollController? controller;

  /// True for reversed lists (Arena): figures move the same way as content.
  final bool reverse;
  final double parallax;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _ScenePainter(
              controller: controller,
              resolve: resolve,
              reverse: reverse,
              parallax: parallax,
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.controller,
    required this.resolve,
    required this.reverse,
    required this.parallax,
  }) : super(repaint: controller);

  final ScrollController? controller;
  final SceneResolver resolve;
  final bool reverse;
  final double parallax;

  static const tileH = 920.0;

  double get _pixels {
    final c = controller;
    if (c == null || !c.hasClients || c.positions.length != 1) return 0;
    return c.position.pixels;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pixels = _pixels;
    final frame = resolve(pixels, size.height);
    final bg = frame.tint == null
        ? AppColors.background
        : Color.lerp(AppColors.background, frame.tint, 0.07)!;
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    canvas.drawPicture(SceneCache.grid(size));

    final shift = (pixels * parallax) % tileH;
    final y0 = reverse ? shift - tileH : -shift;
    void layer(FigureSet set, double alpha) {
      if (alpha <= 0.01) return;
      final pic = SceneCache.tile(set, size.width);
      final fade = alpha < 0.99;
      if (fade) {
        canvas.saveLayer(Offset.zero & size, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
      }
      for (var y = y0; y < size.height; y += tileH) {
        canvas.save();
        canvas.translate(0, y);
        canvas.drawPicture(pic);
        canvas.restore();
      }
      if (fade) canvas.restore();
    }

    final t = frame.b == null ? 0.0 : frame.t.clamp(0.0, 1.0);
    layer(frame.a, 1 - t);
    if (frame.b != null && frame.b != frame.a) layer(frame.b!, t);
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.controller != controller || old.reverse != reverse || old.resolve != resolve;
}

/// Records each figure tile / grid once per width. Exposed for tests.
abstract final class SceneCache {
  static final _tiles = <(FigureSet, int), ui.Picture>{};
  static final _grids = <(int, int), ui.Picture>{};
  static int recordings = 0;

  static ui.Picture grid(Size size) {
    final key = (size.width.round(), size.height.round());
    return _grids.putIfAbsent(key, () {
      recordings++;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      final p = Paint()
        ..color = AppColors.grid
        ..strokeWidth = 0.6;
      const step = 28.0;
      for (double x = 0; x <= size.width; x += step) {
        c.drawLine(Offset(x, 0), Offset(x, size.height), p);
      }
      for (double y = 0; y <= size.height; y += step) {
        c.drawLine(Offset(0, y), Offset(size.width, y), p);
      }
      return rec.endRecording();
    });
  }

  static ui.Picture tile(FigureSet set, double width) {
    final key = (set, width.round());
    return _tiles.putIfAbsent(key, () {
      recordings++;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      _drawMotif(c, set.motif, width, _ScenePainter.tileH);
      _drawGlyphs(c, set, width, _ScenePainter.tileH);
      return rec.endRecording();
    });
  }

  static void _drawGlyphs(Canvas c, FigureSet set, double w, double h) {
    final r = math.Random(set.index * 7919 + 17);
    // Fewer, quieter figures: they set the mood without competing with content (U4).
    const count = 8;
    for (var i = 0; i < count; i++) {
      final glyph = set.glyphs[i % set.glyphs.length];
      final size = 28.0 + r.nextDouble() * (i % 4 == 0 ? 60 : 32);
      // Spread rows evenly, jitter columns; keep a margin so tiles stitch.
      final y = (i + 0.5) * h / count + (r.nextDouble() - 0.5) * 30;
      final x = r.nextDouble() * (w - size);
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(glyph.codePoint),
          style: TextStyle(
            fontSize: size,
            fontFamily: glyph.fontFamily,
            package: glyph.fontPackage,
            color: AppColors.doodle,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      c.save();
      c.translate(x + size / 2, y);
      c.rotate((r.nextDouble() - 0.5) * 0.7);
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      c.restore();
      tp.dispose();
    }
  }

  static void _drawMotif(Canvas c, FigureMotif m, double w, double h) {
    final p = Paint()
      ..color = const Color(0x12FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    switch (m) {
      case FigureMotif.pitch:
        final rect = Rect.fromLTWH(24, 60, w - 48, h - 120);
        c.drawRect(rect, p);
        c.drawLine(Offset(rect.left, h / 2), Offset(rect.right, h / 2), p);
        c.drawCircle(Offset(w / 2, h / 2), 70, p);
        c.drawRect(Rect.fromCenter(center: Offset(w / 2, rect.top + 60), width: w * 0.5, height: 120), p);
        c.drawRect(Rect.fromCenter(center: Offset(w / 2, rect.bottom - 60), width: w * 0.5, height: 120), p);
      case FigureMotif.court:
        c.drawArc(Rect.fromCenter(center: Offset(w / 2, 80), width: w * 0.9, height: 420), 0, math.pi, false, p);
        c.drawRect(Rect.fromCenter(center: Offset(w / 2, 150), width: 130, height: 220), p);
        c.drawCircle(Offset(w / 2, h / 2), 60, p);
        c.drawArc(Rect.fromCenter(center: Offset(w / 2, h - 80), width: w * 0.9, height: 420), math.pi, math.pi, false, p);
      case FigureMotif.track:
        final path = Path()
          ..moveTo(-20, 120)
          ..cubicTo(w * 0.9, 60, w * 1.1, 360, w * 0.4, 420)
          ..cubicTo(-w * 0.2, 480, 0, 760, w * 0.8, 700)
          ..cubicTo(w * 1.2, 680, w, 900, w * 0.5, h + 20);
        c.drawPath(path, p..strokeWidth = 14..color = const Color(0x0CFFFFFF));
        c.drawPath(path, Paint()
          ..color = const Color(0x14FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);
      case FigureMotif.tennis:
        final r = Rect.fromLTWH(40, 80, w - 80, h - 160);
        c.drawRect(r, p);
        c.drawLine(Offset(r.left + 30, r.top), Offset(r.left + 30, r.bottom), p);
        c.drawLine(Offset(r.right - 30, r.top), Offset(r.right - 30, r.bottom), p);
        c.drawLine(Offset(r.left, h / 2), Offset(r.right, h / 2), p..strokeWidth = 2.4);
        c.drawLine(Offset(w / 2, h / 2 - 200), Offset(w / 2, h / 2 + 200), p..strokeWidth = 1.6);
        c.drawLine(Offset(r.left + 30, h / 2 - 200), Offset(r.right - 30, h / 2 - 200), p);
        c.drawLine(Offset(r.left + 30, h / 2 + 200), Offset(r.right - 30, h / 2 + 200), p);
      case FigureMotif.net:
        final top = h * 0.42;
        for (double x = 0; x <= w; x += 22) {
          c.drawLine(Offset(x, top), Offset(x, top + 110), p);
        }
        for (double y = top; y <= top + 110; y += 22) {
          c.drawLine(Offset(0, y), Offset(w, y), p);
        }
      case FigureMotif.stars:
        final r = math.Random(99);
        final dot = Paint()..color = const Color(0x22FFFFFF);
        for (var i = 0; i < 40; i++) {
          c.drawCircle(Offset(r.nextDouble() * w, r.nextDouble() * h), 1 + r.nextDouble() * 1.8, dot);
        }
      case FigureMotif.grid:
        for (var i = 0; i < 4; i++) {
          c.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(30 + i * 18.0, 140 + i * 210.0, w * 0.55, 90), const Radius.circular(18)),
            p,
          );
        }
      case FigureMotif.cards:
        for (var i = 0; i < 4; i++) {
          final r = Rect.fromLTWH(w * 0.12, 120 + i * 190.0, w * 0.76, 64);
          c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)), p);
          final tp = TextPainter(
            text: TextSpan(
              text: 'ABCD'[i],
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0x14FFFFFF)),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(c, Offset(r.left + 18, r.center.dy - tp.height / 2));
          tp.dispose();
        }
      case FigureMotif.lines:
        for (double y = 100; y < h; y += 38) {
          c.drawLine(Offset(w * 0.08, y), Offset(w * 0.6, y), p);
        }
      case FigureMotif.hex:
        for (var i = 0; i < 6; i++) {
          final center = Offset((i.isEven ? 0.25 : 0.72) * w, 90 + i * 150.0);
          final path = Path();
          for (var k = 0; k < 6; k++) {
            final a = math.pi / 3 * k;
            final pt = center + Offset(math.cos(a), math.sin(a)) * 46;
            k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          }
          c.drawPath(path..close(), p);
        }
    }
  }
}

/// Owns a [ScrollController] for a scrollable built in [builder] and paints
/// the themed background behind it — for stateless tab screens.
class ScrollScene extends StatefulWidget {
  const ScrollScene({super.key, required this.resolve, required this.builder});

  final SceneResolver resolve;
  final Widget Function(BuildContext context, ScrollController controller) builder;

  @override
  State<ScrollScene> createState() => _ScrollSceneState();
}

class _ScrollSceneState extends State<ScrollScene> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SceneBackground(
        controller: _controller,
        resolve: widget.resolve,
        child: widget.builder(context, _controller),
      );
}
