import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Pure geometry of one Arena chapter segment (stages, branch fans, bonus
/// bubbles, final, "start here" tooltip, chapter banner).
///
/// Kept separate from the widget so a test can assert that no two elements
/// touch, for every chapter, screen width and progress state
/// (`test/arena_layout_test.dart`). Change positions here, then run it.
/// A layout element: a circle (center + radius) or a rectangle.
typedef Shape = ({String name, Offset? center, double radius, Rect? rect});

class ArenaSegmentLayout {
  ArenaSegmentLayout({
    required this.width,
    required this.mirror,
    required this.currentStage,
    required List<int> branchCounts,
    required int bonusCount,
    required this.seasonFinale,
    bool placeBonus = true,
  }) {
    Offset at(Offset f) => Offset((mirror ? 1 - f.dx : f.dx) * width, f.dy * height);

    for (var s = 0; s < branchCounts.length && s < _stagePos.length; s++) {
      final center = at(_stagePos[s]);
      final size = s == currentStage ? stageBig : stageSmall;
      stages.add(center);
      stageSizes.add(size);

      final n = branchCounts[s];
      final r = size / 2 + 40;
      final spread = n >= 4 ? 2.3 : 1.8; // radians; keeps neighbours ≥ 15 px apart
      // A wide 4-question fan on the last stage would reach up into the Final
      // label; tilt it downward, away from the Final.
      final base = _branchDir[s] + (s == _stagePos.length - 1 && n >= 4 ? 0.3 : 0.0);
      final dir = mirror ? math.pi - base : base;
      branches.add([
        for (var q = 0; q < n; q++)
          center + Offset.fromDirection(n <= 1 ? dir : dir - spread / 2 + spread * q / (n - 1), r),
      ]);
    }
    finalCenter = at(_finalPos);
    finalSize = seasonFinale ? 116 : 100;
    finalLabel = Rect.fromCenter(
      center: finalCenter + Offset(0, finalSize / 2 + 23),
      width: 160,
      height: 22,
    );
    banner = Rect.fromLTWH(bannerSide, height - bannerBottom - bannerHeight, width - 2 * bannerSide, bannerHeight);

    // Tooltip sits beside the active stage, on the side opposite its branch
    // fan (like the reference design), never under it where the banner is.
    if (currentStage >= 0 && currentStage < stages.length) {
      final c = stages[currentStage];
      final half = stageSizes[currentStage] / 2;
      final fanRight = math.cos(mirror ? math.pi - _branchDir[currentStage] : _branchDir[currentStage]) > 0;
      tooltipOnLeft = fanRight;
      if (fanRight) {
        final right = c.dx - half - tooltipGap;
        final left = math.max(edge, right - tooltipMaxWidth);
        tooltip = Rect.fromLTRB(left, c.dy - tooltipHeight / 2, right, c.dy + tooltipHeight / 2);
      } else {
        final left = c.dx + half + tooltipGap;
        final right = math.min(width - edge, left + tooltipMaxWidth);
        tooltip = Rect.fromLTRB(left, c.dy - tooltipHeight / 2, right, c.dy + tooltipHeight / 2);
      }
    }

    if (placeBonus && bonusCount > 0) {
      // Bonus bubbles take the first candidate spot that stays clear of
      // everything for EVERY progress state, so they never jump around.
      final layouts = [
        for (final cur in const [-1, 0, 1, 2])
          ArenaSegmentLayout(
            width: width,
            mirror: mirror,
            currentStage: cur,
            branchCounts: branchCounts,
            bonusCount: 0,
            seasonFinale: seasonFinale,
            placeBonus: false,
          ),
      ];
      for (var b = 0; b < bonusCount && b < _bonusCandidates.length; b++) {
        // First candidate that is fully clear wins; otherwise the one with
        // the most room (narrow screens).
        Offset? best;
        var bestGap = double.negativeInfinity;
        for (final f in _bonusCandidates[b]) {
          final p = at(f);
          if (p.dx - bonusSize / 2 < edge || p.dx + bonusSize / 2 > width - edge) continue;
          final me = (name: 'bonus', center: p, radius: bonusSize / 2, rect: null);
          var worst = double.infinity;
          for (final o in bonus) {
            worst = math.min(worst, (o - p).distance - bonusSize);
          }
          for (final lay in layouts) {
            for (final sh in lay.shapes) {
              worst = math.min(worst, gapBetween(me, sh));
            }
          }
          if (worst >= clearance) {
            best = p;
            break;
          }
          if (worst > bestGap) {
            bestGap = worst;
            best = p;
          }
        }
        bonus.add(best ?? at(_bonusCandidates[b].first));
      }
    }
  }

  /// Minimum free space around bonus bubbles when choosing their spot.
  static const clearance = 14.0;

  /// Free space between two shapes (negative = overlap).
  static double gapBetween(Shape a, Shape b) {
    if (a.center != null && b.center != null) {
      return (a.center! - b.center!).distance - a.radius - b.radius;
    }
    if (a.rect != null && b.rect != null) {
      if (a.rect!.overlaps(b.rect!)) return -1;
      final dx = math.max(0.0, math.max(a.rect!.left - b.rect!.right, b.rect!.left - a.rect!.right));
      final dy = math.max(0.0, math.max(a.rect!.top - b.rect!.bottom, b.rect!.top - a.rect!.bottom));
      return math.sqrt(dx * dx + dy * dy);
    }
    final circle = a.center != null ? a : b;
    final rect = a.rect ?? b.rect!;
    final c = circle.center!;
    final nearest = Offset(c.dx.clamp(rect.left, rect.right), c.dy.clamp(rect.top, rect.bottom));
    return (c - nearest).distance - circle.radius;
  }

  static const height = 780.0;
  static const stageSmall = 62.0;
  static const stageBig = 104.0;
  static const branchSize = 36.0;
  static const bonusSize = 48.0;
  static const tooltipMaxWidth = 140.0;
  static const tooltipHeight = 44.0;
  static const tooltipGap = 12.0;
  static const bannerHeight = 74.0;
  static const bannerBottom = 6.0;
  static const bannerSide = 16.0;
  static const edge = 6.0;

  // Fractional positions (x, y from top); mirrored on even chapters.
  static const _stagePos = [Offset(0.50, 0.70), Offset(0.335, 0.545), Offset(0.62, 0.335)];
  // Branch fan direction per stage (0 = right, pi = left).
  static const _branchDir = [0.0, math.pi, 0.0];
  static const _finalPos = Offset(0.40, 0.125);
  // Candidate spots per bonus bubble, best first (see constructor).
  static const _bonusCandidates = [
    [Offset(0.14, 0.82), Offset(0.12, 0.86), Offset(0.86, 0.86)],
    [
      Offset(0.88, 0.47), Offset(0.90, 0.455), Offset(0.89, 0.62), Offset(0.12, 0.42),
      Offset(0.90, 0.60), Offset(0.12, 0.66), Offset(0.88, 0.22), Offset(0.12, 0.25),
      Offset(0.90, 0.50), Offset(0.88, 0.66), Offset(0.10, 0.62), Offset(0.12, 0.20),
    ],
  ];

  final double width;
  final bool mirror;
  final int currentStage;
  final bool seasonFinale;

  final stages = <Offset>[];
  final stageSizes = <double>[];
  final branches = <List<Offset>>[];
  final bonus = <Offset>[];
  late final Offset finalCenter;
  late final double finalSize;
  late final Rect finalLabel;
  late final Rect banner;
  Rect? tooltip;

  /// Tooltip is left of the stage → its arrow points right.
  bool tooltipOnLeft = true;

  /// Every element as a circle (center, radius) or rectangle, for spacing checks.
  List<Shape> get shapes => [
        for (var s = 0; s < stages.length; s++) (name: 'stage$s', center: stages[s], radius: stageSizes[s] / 2, rect: null),
        for (var s = 0; s < branches.length; s++)
          for (var q = 0; q < branches[s].length; q++)
            (name: 'branch$s.$q', center: branches[s][q], radius: branchSize / 2, rect: null),
        for (var b = 0; b < bonus.length; b++) (name: 'bonus$b', center: bonus[b], radius: bonusSize / 2, rect: null),
        (name: 'final', center: finalCenter, radius: finalSize / 2, rect: null),
        (name: 'finalLabel', center: null, radius: 0, rect: finalLabel),
        (name: 'banner', center: null, radius: 0, rect: banner),
        if (tooltip != null) (name: 'tooltip', center: null, radius: 0, rect: tooltip),
      ];
}
