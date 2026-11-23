import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/analysis_models.dart';
import '../../core/l10n.dart';
import 'analysis_ui.dart' show fmtNum;

/// Fonts embedded in the PDF (Noto Sans, OFL — assets/fonts/OFL.txt). The PDF
/// standard fonts have no ş/ğ/ı/ß, so Turkish and German need a real font.
class ReportPdfFonts {
  const ReportPdfFonts({required this.regular, required this.bold});
  final pw.Font regular;
  final pw.Font bold;

  static Future<ReportPdfFonts> load() async => ReportPdfFonts(
    regular: pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf')),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Bold.ttf')),
  );
}

/// The coach report as a printable A4 PDF (export / share from the report screen).
/// [full] mirrors Entitlements.analysisFullReport: the free tier exports exactly
/// what it sees on screen (score, hook, profile, top fix).
abstract final class ReportPdf {
  static const _gold = PdfColor.fromInt(0xFFB8860B);
  static const _ink = PdfColor.fromInt(0xFF1C1C1E);
  static const _muted = PdfColor.fromInt(0xFF6B6B70);
  static const _line = PdfColor.fromInt(0xFFE3E3E6);
  static const _good = PdfColor.fromInt(0xFF2E9E5B);
  static const _warn = PdfColor.fromInt(0xFFD9822B);
  static const _bad = PdfColor.fromInt(0xFFD64545);

  static PdfColor _scoreColor(int s) => s >= 75
      ? _good
      : s >= 55
      ? _warn
      : _bad;

  static String fileName(AnalysisReport r) {
    final d = DateFormat('yyyy-MM-dd').format(r.createdAt);
    return 'agon-${r.skillId.replaceAll('.', '-')}-$d.pdf';
  }

  static Future<Uint8List> build({
    required AnalysisReport report,
    required AppLocalizations l,
    required ReportPdfFonts fonts,
    required bool full,
  }) async {
    await initializeDateFormatting(l.localeName);
    final r = report;
    final skill = AnalysisCatalog.byId(r.skillId);
    final profile = skill?.profile(r.profileId);
    final fixes = full ? r.fixes : r.fixes.take(1).toList();
    final date = DateFormat.yMMMMd(l.localeName).add_Hm().format(r.createdAt);
    String sec(double t) => l.analysisAt(t.toStringAsFixed(1));

    final doc = pw.Document(title: '${l.analysisPdfTitle} · ${skill?.title ?? r.skillId}', author: 'Agon');
    final theme = pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold);

    pw.Widget section(String title) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
      child: pw.Text(
        title,
        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _ink),
      ),
    );

    // Inseparable: a card never splits across pages (no empty frame at the page end).
    pw.Widget card(pw.Widget child, {PdfColor border = _line}) => pw.Inseparable(
      child: pw.Container(
        width: double.infinity,
        margin: const pw.EdgeInsets.only(bottom: 8),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: border, width: 0.8),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        ),
        child: child,
      ),
    );

    pw.Widget tag(String text, PdfColor color) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: pw.BoxDecoration(
        color: _tint(color),
        border: pw.Border.all(color: color, width: 0.6),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        text,
        style: pw.TextStyle(fontSize: 8, color: color, fontWeight: pw.FontWeight.bold),
      ),
    );

    String level(AnalysisLevel v) => switch (v) {
      AnalysisLevel.beginner => l.analysisLevelBeginner,
      AnalysisLevel.intermediate => l.analysisLevelIntermediate,
      AnalysisLevel.advanced => l.analysisLevelAdvanced,
    };
    String verdict(PhaseVerdict v) => switch (v) {
      PhaseVerdict.good => l.analysisVerdictGood,
      PhaseVerdict.improve => l.analysisVerdictImprove,
      PhaseVerdict.miss => l.analysisVerdictMiss,
    };
    PdfColor verdictColor(PhaseVerdict v) => switch (v) {
      PhaseVerdict.good => _good,
      PhaseVerdict.improve => _warn,
      PhaseVerdict.miss => _bad,
    };

    final body = <pw.Widget>[
      // Header: product, move, date.
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'AGON · ${l.analysisPdfTitle.toUpperCase()}',
                  style: pw.TextStyle(fontSize: 9, letterSpacing: 1.2, color: _gold, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 4),
                pw.Text(skill?.title ?? r.skillId, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
                if (skill != null)
                  pw.Text(skill.sport.label(l), style: const pw.TextStyle(fontSize: 11, color: _muted)),
                pw.SizedBox(height: 2),
                pw.Text(date, style: const pw.TextStyle(fontSize: 9, color: _muted)),
              ],
            ),
          ),
          // Score badge.
          pw.Container(
            width: 74,
            height: 74,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: _scoreColor(r.score), width: 4),
            ),
            child: pw.Text(
              '${r.score}',
              style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold, color: _scoreColor(r.score)),
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          tag(level(r.level), _scoreColor(r.score)),
          tag(l.analysisConfidence((r.confidence * 100).round()), _muted),
          if (r.measured) tag(l.analysisMeasuredBadge, _good),
          if (r.sample) tag(l.analysisSampleBadge, _warn),
        ],
      ),
      pw.SizedBox(height: 14),
      // Hook.
      card(
        pw.Text('“${r.hook}”', style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, lineSpacing: 2)),
        border: _gold,
      ),
      if (profile != null)
        card(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(l.analysisProfile, style: const pw.TextStyle(fontSize: 9, color: _muted)),
              pw.Text(
                profile.title,
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _gold),
              ),
              pw.SizedBox(height: 2),
              pw.Text(profile.text, style: const pw.TextStyle(fontSize: 10.5)),
            ],
          ),
        ),
      if (fixes.isNotEmpty) section(l.analysisFixes),
      for (var i = 0; i < fixes.length; i++)
        card(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      '${i + 1}. ${fixes[i].title}',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                  if (fixes[i].t != null)
                    pw.Text(sec(fixes[i].t!), style: const pw.TextStyle(fontSize: 9, color: _muted)),
                ],
              ),
              pw.SizedBox(height: 3),
              pw.Text(fixes[i].why, style: const pw.TextStyle(fontSize: 10.5)),
              pw.SizedBox(height: 5),
              pw.Text(
                l.analysisDrill,
                style: pw.TextStyle(fontSize: 9, color: _gold, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(fixes[i].drill, style: const pw.TextStyle(fontSize: 10.5)),
            ],
          ),
        ),
      if (full && r.observations.isNotEmpty) ...[
        section(l.analysisNoticed),
        for (final o in r.observations)
          card(
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(child: pw.Text(o.text, style: const pw.TextStyle(fontSize: 10.5))),
                pw.SizedBox(width: 8),
                pw.Text(sec(o.t), style: const pw.TextStyle(fontSize: 9, color: _muted)),
              ],
            ),
          ),
      ],
      if (full && skill != null && r.phases.isNotEmpty) ...[
        section(l.analysisPhases),
        for (final p in r.phases)
          if (skill.phase(p.phaseId) case final spec?)
            card(
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          '${spec.title}  ·  ${NumberFormat.percentPattern(l.localeName).format(spec.weight)}',
                          style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      tag(verdict(p.verdict), verdictColor(p.verdict)),
                      pw.SizedBox(width: 6),
                      pw.Text(
                        '${p.score}',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: verdictColor(p.verdict),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(p.note, style: const pw.TextStyle(fontSize: 10.5)),
                  pw.SizedBox(height: 2),
                  pw.Text(sec(p.t), style: const pw.TextStyle(fontSize: 9, color: _muted)),
                ],
              ),
            ),
      ],
      if (full && skill != null && r.metrics.isNotEmpty) ...[
        section(l.analysisMetrics),
        pw.TableHelper.fromTextArray(
          border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.6)),
          headerStyle: pw.TextStyle(fontSize: 9, color: _muted, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 10.5),
          headerDecoration: const pw.BoxDecoration(),
          cellAlignments: {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight},
          headers: [l.analysisMetrics, '', ''],
          data: [
            for (final e in r.metrics.entries)
              if (skill.metric(e.key) case final m?)
                [
                  m.title,
                  '${fmtNum(e.value)}${_unit(m.unit)}',
                  l.analysisTarget(fmtNum(m.lo), '${fmtNum(m.hi)}${_unit(m.unit)}'),
                ],
          ],
        ),
      ],
    ];

    doc.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 36),
        build: (_) => body,
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6)),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  '${l.analysisNotMedical}  ${l.analysisPdfFooter}',
                  style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                ),
              ),
              pw.Text('${ctx.pageNumber}/${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
            ],
          ),
        ),
      ),
    );
    return await doc.save();
  }

  /// 12 % of [c] over white (light chip background, readable dark text).
  static PdfColor _tint(PdfColor c) =>
      PdfColor(1 - (1 - c.red) * 0.12, 1 - (1 - c.green) * 0.12, 1 - (1 - c.blue) * 0.12);

  static String _unit(String u) => u.isEmpty ? '' : (u == '°' || u == '%' ? u : ' $u');
}
