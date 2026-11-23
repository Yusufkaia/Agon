import 'dart:io';
import 'dart:typed_data';

import 'package:agon/data/analysis_models.dart';
import 'package:agon/features/analysis/analysis_service.dart';
import 'package:agon/features/analysis/pose/pose_metrics.dart';
import 'package:agon/features/analysis/report_pdf.dart';
import 'package:agon/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;

import 'helpers.dart';

void main() {
  setUpAll(loadBundledContent);

  pw.Font font(String name) =>
      pw.Font.ttf(ByteData.sublistView(File('assets/fonts/$name.ttf').readAsBytesSync()));
  final fonts = ReportPdfFonts(regular: font('NotoSans-Regular'), bold: font('NotoSans-Bold'));

  AnalysisReport report() => SampleReports.build(
        AnalysisRequest(
          skill: AnalysisCatalog.byId('football.free_kick')!,
          videoPath: '/tmp/x.mov',
          videoBytes: 4200000,
          durationSeconds: 6.4,
        ),
        now: DateTime(2026, 11, 23, 20, 15),
        pose: const PoseAnalysis(
          metrics: {'plant_knee': 128, 'trunk_lean': 12, 'approach_steps': 4},
          phaseTimes: {'approach': 0.6, 'plant': 1.1, 'contact': 1.2, 'follow': 1.5},
          detectedRatio: 0.9,
          crowded: false,
        ),
      );

  for (final lang in ['tr', 'en', 'de']) {
    test('coach report PDF builds in $lang (full and free)', () async {
      final l = lookupAppLocalizations(Locale(lang));
      final r = report();
      final full = await ReportPdf.build(report: r, l: l, fonts: fonts, full: true);
      final free = await ReportPdf.build(report: r, l: l, fonts: fonts, full: false);
      for (final bytes in [full, free]) {
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
      // Free exports only what it sees on screen (no phases, metrics, other fixes).
      expect(free.length, lessThan(full.length));
      // Visual check: AGON_PDF_OUT=/some/dir flutter test test/report_pdf_test.dart
      final out = Platform.environment['AGON_PDF_OUT'];
      if (out != null) File('$out/report_$lang.pdf').writeAsBytesSync(full);
    });
  }

  test('file name is dated and filesystem-safe', () {
    expect(ReportPdf.fileName(report()), 'agon-football-free_kick-2026-11-23.pdf');
  });
}
