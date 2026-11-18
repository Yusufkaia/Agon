import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player_state.dart';

/// Single source of truth for Free vs Agon Pro. See docs/pro-vs-free.md.
///
/// We are building the Pro version first; restrictions are switched on in
/// Faz 4 by setting [devUnlockAll] to false. Never hard-code these numbers
/// in screens — read them from here.
class Entitlements {
  const Entitlements({required this.isPro});

  /// While true, everyone is treated as Pro.
  static const devUnlockAll = true;

  final bool isPro;

  int get guessQuestionsPerCase => isPro ? 10 : 5;

  /// null = unlimited.
  int? get dailyQuizPacks => isPro ? null : 5;
  int? get mistakesLimit => isPro ? null : 20;
  int? get historyDays => isPro ? null : 7;

  double get starMultiplier => isPro ? 1.5 : 1.0;
  int get freeStreakFreezesPerMonth => isPro ? 2 : 0;

  /// Detailed story reads cost 1 🔑 on the free tier.
  bool get freeDetailedReads => isPro;
  bool get storyAnalysis => isPro;
  bool get storyAudio => isPro;
  bool get guessArchive => isPro;
  bool get guessTraining => isPro;
  bool get earlyAccess => isPro;
}

final entitlementsProvider = Provider<Entitlements>((ref) {
  final paid = ref.watch(playerProvider.select((p) => p.isPro));
  return Entitlements(isPro: Entitlements.devUnlockAll || paid);
});
