import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/analysis_models.dart';
import 'entitlements.dart';
import 'settings_state.dart';

/// AI Analiz: report history, monthly quota and the one-time consent.
/// Persisted on device (key [storageKey]).
class AnalysisState {
  const AnalysisState({
    this.reports = const [],
    this.month = '',
    this.usedThisMonth = 0,
    this.consented = false,
  });

  /// Newest first.
  final List<AnalysisReport> reports;

  /// "yyyy-mm" the counter below belongs to.
  final String month;
  final int usedThisMonth;
  final bool consented;

  AnalysisState copyWith({List<AnalysisReport>? reports, String? month, int? usedThisMonth, bool? consented}) =>
      AnalysisState(
        reports: reports ?? this.reports,
        month: month ?? this.month,
        usedThisMonth: usedThisMonth ?? this.usedThisMonth,
        consented: consented ?? this.consented,
      );

  Map<String, dynamic> toJson() => {
        'reports': [for (final r in reports) r.toJson()],
        'month': month,
        'used': usedThisMonth,
        'consented': consented,
      };

  static AnalysisState fromJson(Map<String, dynamic> j) => AnalysisState(
        reports: [
          for (final r in (j['reports'] as List? ?? const []))
            if (r is Map) AnalysisReport.fromJson(r.cast()),
        ],
        month: j['month'] as String? ?? '',
        usedThisMonth: (j['used'] as num?)?.toInt() ?? 0,
        consented: j['consented'] as bool? ?? false,
      );
}

class AnalysisController extends Notifier<AnalysisState> {
  static const storageKey = 'analysis.v1';
  static const maxReports = 100;

  /// Injectable clock (tests).
  static DateTime Function() clock = DateTime.now;

  static String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

  @override
  AnalysisState build() {
    final prefs = ref.watch(sharedPrefsProvider);
    listenSelf((_, next) => prefs.setString(storageKey, jsonEncode(next.toJson())));
    final raw = prefs.getString(storageKey);
    var s = const AnalysisState();
    if (raw != null) {
      try {
        s = AnalysisState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } on FormatException {
        s = const AnalysisState();
      } on TypeError {
        s = const AnalysisState();
      }
    }
    return _rolled(s);
  }

  /// New calendar month → the counter starts again.
  AnalysisState _rolled(AnalysisState s) {
    final m = monthKey(clock());
    return s.month == m ? s : s.copyWith(month: m, usedThisMonth: 0);
  }

  void refreshMonth() => state = _rolled(state);

  int remaining(Entitlements e) {
    final s = _rolled(state);
    return (e.analysesPerMonth - s.usedThisMonth).clamp(0, e.analysesPerMonth);
  }

  void giveConsent() => state = state.copyWith(consented: true);

  /// Called only when an analysis succeeded (a failed one never costs quota).
  void addReport(AnalysisReport r) {
    final s = _rolled(state);
    state = s.copyWith(
      reports: [r, ...s.reports].take(maxReports).toList(),
      usedThisMonth: s.usedThisMonth + 1,
    );
  }

  void delete(String id) => state = state.copyWith(reports: [for (final r in state.reports) if (r.id != id) r]);

  /// Previous attempt at the same skill (for "since last time").
  AnalysisReport? previousFor(String skillId, {String? before}) {
    var past = before == null;
    for (final r in state.reports) {
      if (!past) {
        if (r.id == before) past = true;
        continue;
      }
      if (r.skillId == skillId) return r;
    }
    return null;
  }
}

final analysisProvider = NotifierProvider<AnalysisController, AnalysisState>(AnalysisController.new);
