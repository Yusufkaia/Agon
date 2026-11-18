// Spacing guard for the Arena map: no two elements of a chapter segment may
// touch (tooltip, banner, stages, branch questions, bonus, final + label).
import 'package:agon/data/content.dart';
import 'package:agon/features/arena/arena_segment_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Minimum free space between any two elements, in logical pixels.
const minGap = 10.0;

double _gap(Shape a, Shape b) => ArenaSegmentLayout.gapBetween(a, b);

void main() {
  setUpAll(loadBundledContent);
  const widths = [340.0, 360.0, 375.0, 393.0, 402.0, 430.0, 440.0];

  test('no two Arena elements touch — every chapter, width and progress state', () {
    final failures = <String>[];
    for (final chapter in Content.chapters) {
      for (final w in widths) {
        for (final current in [-1, 0, 1, 2]) {
          final lay = ArenaSegmentLayout(
            width: w,
            mirror: chapter.number.isEven,
            currentStage: current,
            branchCounts: [for (final s in chapter.stages) s.branchQuestions.length],
            bonusCount: chapter.bonus.length,
            seasonFinale: chapter.isSeasonFinale,
          );
          final shapes = lay.shapes;
          for (var i = 0; i < shapes.length; i++) {
            for (var j = i + 1; j < shapes.length; j++) {
              final g = _gap(shapes[i], shapes[j]);
              if (g < minGap) {
                failures.add('ch${chapter.number} w=$w current=$current: '
                    '${shapes[i].name} ↔ ${shapes[j].name} gap ${g.toStringAsFixed(1)}');
              }
            }
          }
        }
      }
    }
    expect(failures, isEmpty, reason: failures.take(20).join('\n'));
  });

  test('everything stays inside the segment (no clipping at screen edges)', () {
    for (final chapter in Content.chapters) {
      for (final w in widths) {
        for (final current in [-1, 0, 1, 2]) {
          final lay = ArenaSegmentLayout(
            width: w,
            mirror: chapter.number.isEven,
            currentStage: current,
            branchCounts: [for (final s in chapter.stages) s.branchQuestions.length],
            bonusCount: chapter.bonus.length,
            seasonFinale: chapter.isSeasonFinale,
          );
          final bounds = Rect.fromLTWH(0, 0, w, ArenaSegmentLayout.height);
          for (final s in lay.shapes) {
            final r = s.rect ?? Rect.fromCircle(center: s.center!, radius: s.radius);
            expect(bounds.contains(r.topLeft) && bounds.contains(r.bottomRight), isTrue,
                reason: 'ch${chapter.number} w=$w current=$current ${s.name} $r');
          }
        }
      }
    }
  });

  test('"start here" tooltip is clearly above the chapter banner', () {
    final lay = ArenaSegmentLayout(
      width: 402,
      mirror: false,
      currentStage: 0,
      branchCounts: const [4, 3, 4],
      bonusCount: 2,
      seasonFinale: false,
    );
    expect(lay.banner.top - lay.tooltip!.bottom, greaterThanOrEqualTo(40));
  });
}
