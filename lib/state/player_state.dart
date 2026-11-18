import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import 'entitlements.dart';

/// Shop items purchasable with stars. Texts are localized in the UI.
enum ShopItem {
  streakFreeze(50),
  streakRepair(120),
  doubleXp(80),
  fiftyFifty(30),
  skip(25);

  const ShopItem(this.price);
  final int price;
}

class PlayerState {
  const PlayerState({
    this.username = 'AgonUser',
    this.streak = 0,
    this.longestStreak = 0,
    this.stars = 0,
    this.xp = 0,
    this.dailyDone = 0,
    this.dailyTotal = 3,
    this.keyWallet = 0,
    this.openedStages = const {},
    this.readStages = const {},
    this.branchAnswers = const {},
    this.completedStages = const {},
    this.completedChapters = const {},
    this.completedBonus = const {},
    this.correctAnswers = 0,
    this.solvedEvents = 0,
    this.inventory = const {},
    this.favouriteSports = const {SportType.football, SportType.basketball, SportType.formula1},
    this.isPro = false,
  });

  final String username;
  final int streak;
  final int longestStreak;
  final int stars;
  final int xp;
  final int dailyDone;
  final int dailyTotal;
  /// 🔑 balance. Earned: stage completed, bonus question, all daily tasks.
  /// Spent: detailed story read on the free tier (docs/experience-plan.md D1).
  final int keyWallet;

  /// Stages whose story card was opened ("Devam et") → branches unlocked.
  final Set<String> openedStages;

  /// Stages whose detailed story is unlocked (re-reading is free).
  final Set<String> readStages;

  /// Branch question id (`stageId#i`) → answered correctly?
  final Map<String, bool> branchAnswers;

  /// Stages whose branch questions are all answered.
  final Set<String> completedStages;
  final Set<String> completedChapters;
  final Set<String> completedBonus;
  final int correctAnswers;
  final int solvedEvents;
  final Map<ShopItem, int> inventory;
  final Set<SportType> favouriteSports;

  /// Real purchase state (StoreKit). See [Entitlements] for effective access.
  final bool isPro;

  static const xpPerLevel = 100;
  int get level => xp ~/ xpPerLevel + 1;
  int get levelXp => xp % xpPerLevel;
  int get purchasedCount => inventory.values.fold(0, (a, b) => a + b);
  int get keys => keyWallet;

  PlayerState copyWith({
    int? streak,
    int? longestStreak,
    int? stars,
    int? xp,
    int? dailyDone,
    int? keyWallet,
    Set<String>? openedStages,
    Set<String>? readStages,
    Map<String, bool>? branchAnswers,
    Set<String>? completedStages,
    Set<String>? completedChapters,
    Set<String>? completedBonus,
    int? correctAnswers,
    int? solvedEvents,
    Map<ShopItem, int>? inventory,
    Set<SportType>? favouriteSports,
    bool? isPro,
  }) {
    return PlayerState(
      username: username,
      streak: streak ?? this.streak,
      longestStreak: longestStreak ?? this.longestStreak,
      stars: stars ?? this.stars,
      xp: xp ?? this.xp,
      dailyDone: dailyDone ?? this.dailyDone,
      dailyTotal: dailyTotal,
      keyWallet: keyWallet ?? this.keyWallet,
      openedStages: openedStages ?? this.openedStages,
      readStages: readStages ?? this.readStages,
      branchAnswers: branchAnswers ?? this.branchAnswers,
      completedStages: completedStages ?? this.completedStages,
      completedChapters: completedChapters ?? this.completedChapters,
      completedBonus: completedBonus ?? this.completedBonus,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      solvedEvents: solvedEvents ?? this.solvedEvents,
      inventory: inventory ?? this.inventory,
      favouriteSports: favouriteSports ?? this.favouriteSports,
      isPro: isPro ?? this.isPro,
    );
  }
}

/// In-memory player progress. Persistence is a Faz 0 item.
class PlayerController extends Notifier<PlayerState> {
  @override
  PlayerState build() => const PlayerState();

  void addReward({int stars = 0, int xp = 0}) {
    final doubleXp = (state.inventory[ShopItem.doubleXp] ?? 0) > 0;
    // Computed locally: entitlementsProvider depends on this provider, so
    // reading it here would be a circular dependency.
    final mult = Entitlements(isPro: Entitlements.devUnlockAll || state.isPro).starMultiplier;
    state = state.copyWith(
      stars: state.stars + (stars * mult).round(),
      xp: state.xp + (doubleXp ? xp * 2 : xp),
    );
  }

  void recordCorrect([int count = 1]) =>
      state = state.copyWith(correctAnswers: state.correctAnswers + count);

  void completeDailyTask() {
    if (state.dailyDone >= state.dailyTotal) return;
    final done = state.dailyDone + 1;
    var streak = state.streak;
    if (done == 1) streak += 1; // first task of the day keeps the streak alive
    state = state.copyWith(
      dailyDone: done,
      streak: streak,
      longestStreak: streak > state.longestStreak ? streak : null,
      // All daily tasks done → +1 key.
      keyWallet: done == state.dailyTotal ? state.keyWallet + 1 : null,
    );
  }

  /// Story card opened ("Devam et"): the stage's branch questions unlock.
  void openStage(String stageId) {
    if (state.openedStages.contains(stageId)) return;
    state = state.copyWith(openedStages: {...state.openedStages, stageId});
  }

  /// Unlocks the detailed story. Free when [free] (Pro) or already read;
  /// otherwise spends 1 key. Returns false if there is no key to spend.
  bool unlockDetailedRead(String stageId, {required bool free}) {
    if (state.readStages.contains(stageId)) return true;
    if (!free && state.keyWallet < 1) return false;
    state = state.copyWith(
      keyWallet: free ? null : state.keyWallet - 1,
      readStages: {...state.readStages, stageId},
      openedStages: {...state.openedStages, stageId},
    );
    completeDailyTask(); // "read a story"
    return true;
  }

  /// Records a branch answer. Returns true when this answer completed the
  /// stage (all its branch questions answered) — which earns a key.
  bool answerBranch(StoryStage stage, int index, {required bool correct}) {
    final id = stage.branchId(index);
    if (state.branchAnswers.containsKey(id)) return false;
    final answers = {...state.branchAnswers, id: correct};
    final done = List.generate(stage.branchQuestions.length, stage.branchId).every(answers.containsKey);
    final newlyDone = done && !state.completedStages.contains(stage.id);
    state = state.copyWith(
      branchAnswers: answers,
      correctAnswers: correct ? state.correctAnswers + 1 : null,
      completedStages: newlyDone ? {...state.completedStages, stage.id} : null,
      keyWallet: newlyDone ? state.keyWallet + 1 : null,
    );
    addReward(stars: correct ? 3 : 0, xp: correct ? 5 : 1);
    if (newlyDone) addReward(xp: 10);
    return newlyDone;
  }

  /// Bonus question answered; a correct answer earns +1 key.
  void completeBonus(String bonusId, {required bool correct}) {
    if (state.completedBonus.contains(bonusId)) return;
    state = state.copyWith(
      completedBonus: {...state.completedBonus, bonusId},
      keyWallet: correct ? state.keyWallet + 1 : null,
      correctAnswers: correct ? state.correctAnswers + 1 : null,
    );
    addReward(stars: correct ? 5 : 0, xp: correct ? 5 : 1);
  }

  void completeChapter(String chapterId) {
    if (state.completedChapters.contains(chapterId)) return;
    state = state.copyWith(
      completedChapters: {...state.completedChapters, chapterId},
      solvedEvents: state.solvedEvents + 1,
    );
  }

  void solvedEvent() => state = state.copyWith(solvedEvents: state.solvedEvents + 1);

  bool buy(ShopItem item) {
    if (state.stars < item.price) return false;
    state = state.copyWith(
      stars: state.stars - item.price,
      inventory: {...state.inventory, item: (state.inventory[item] ?? 0) + 1},
    );
    return true;
  }

  void toggleFavourite(SportType sport) {
    final set = {...state.favouriteSports};
    set.contains(sport) ? set.remove(sport) : set.add(sport);
    state = state.copyWith(favouriteSports: set);
  }

  /// Placeholder until StoreKit / RevenueCat is wired.
  void setPro(bool value) => state = state.copyWith(isPro: value);
}

final playerProvider =
    NotifierProvider<PlayerController, PlayerState>(PlayerController.new);
