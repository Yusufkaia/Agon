import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import 'entitlements.dart';
import 'settings_state.dart';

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
    this.avatar = 0,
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
    this.dailyDay,
    this.lastStreakDay,
  });

  final String username;

  /// Index into the profile's ready-made avatars.
  final int avatar;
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

  /// Day (yyyy-mm-dd) that [dailyDone] counts for.
  final String? dailyDay;

  /// Last day the streak was extended (first daily task of that day).
  final String? lastStreakDay;

  static const xpPerLevel = 100;
  int get level => xp ~/ xpPerLevel + 1;
  int get levelXp => xp % xpPerLevel;
  int get purchasedCount => inventory.values.fold(0, (a, b) => a + b);
  int get keys => keyWallet;

  PlayerState copyWith({
    String? username,
    int? avatar,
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
    String? dailyDay,
    String? lastStreakDay,
  }) {
    return PlayerState(
      username: username ?? this.username,
      avatar: avatar ?? this.avatar,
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
      dailyDay: dailyDay ?? this.dailyDay,
      lastStreakDay: lastStreakDay ?? this.lastStreakDay,
    );
  }

  // ---------------------------------------------------------------- storage

  static const schemaVersion = 1;

  Map<String, Object?> toJson() => {
        'v': schemaVersion,
        'username': username,
        'avatar': avatar,
        'streak': streak,
        'longestStreak': longestStreak,
        'stars': stars,
        'xp': xp,
        'dailyDone': dailyDone,
        'dailyDay': dailyDay,
        'lastStreakDay': lastStreakDay,
        'keyWallet': keyWallet,
        'openedStages': openedStages.toList(),
        'readStages': readStages.toList(),
        'branchAnswers': branchAnswers,
        'completedStages': completedStages.toList(),
        'completedChapters': completedChapters.toList(),
        'completedBonus': completedBonus.toList(),
        'correctAnswers': correctAnswers,
        'solvedEvents': solvedEvents,
        'inventory': {for (final e in inventory.entries) e.key.name: e.value},
        'favouriteSports': [for (final s in favouriteSports) s.name],
        'isPro': isPro,
      };

  /// Tolerant reader: unknown/missing fields fall back to defaults so an
  /// app update never wipes progress.
  factory PlayerState.fromJson(Map<String, dynamic> j) {
    Set<String> strings(Object? v) => {...?(v as List?)?.whereType<String>()};
    int n(Object? v) => v is int ? v : 0;
    const d = PlayerState();
    final fav = {...?(j['favouriteSports'] as List?)?.map((e) => SportType.byName(e as String)).whereType<SportType>()};
    return PlayerState(
      username: j['username'] as String? ?? d.username,
      avatar: n(j['avatar']),
      streak: n(j['streak']),
      longestStreak: n(j['longestStreak']),
      stars: n(j['stars']),
      xp: n(j['xp']),
      dailyDone: n(j['dailyDone']),
      dailyDay: j['dailyDay'] as String?,
      lastStreakDay: j['lastStreakDay'] as String?,
      keyWallet: n(j['keyWallet']),
      openedStages: strings(j['openedStages']),
      readStages: strings(j['readStages']),
      branchAnswers: {
        for (final e in ((j['branchAnswers'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is bool) e.key as String: e.value as bool,
      },
      completedStages: strings(j['completedStages']),
      completedChapters: strings(j['completedChapters']),
      completedBonus: strings(j['completedBonus']),
      correctAnswers: n(j['correctAnswers']),
      solvedEvents: n(j['solvedEvents']),
      inventory: {
        for (final e in ((j['inventory'] as Map?) ?? const {}).entries)
          for (final item in ShopItem.values)
            if (item.name == e.key && e.value is int) item: e.value as int,
      },
      favouriteSports: fav.isEmpty && j['favouriteSports'] == null ? d.favouriteSports : fav,
      isPro: j['isPro'] as bool? ?? false,
    );
  }
}

/// yyyy-mm-dd in local time.
String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Player progress, persisted on device (shared_preferences, key [storageKey]).
/// Every state change is saved; on load and app resume [rollover] resets
/// the daily tasks and keeps or breaks the streak.
class PlayerController extends Notifier<PlayerState> {
  static const storageKey = 'player.v1';

  /// Injectable clock (tests).
  static DateTime Function() clock = DateTime.now;

  @override
  PlayerState build() {
    final prefs = ref.watch(sharedPrefsProvider);
    var loaded = const PlayerState();
    final raw = prefs.getString(storageKey);
    if (raw != null) {
      try {
        loaded = PlayerState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } on FormatException {
        loaded = const PlayerState();
      } on TypeError {
        loaded = const PlayerState();
      }
    }
    listenSelf((_, next) => prefs.setString(storageKey, jsonEncode(next.toJson())));
    return _rolledOver(loaded, clock());
  }

  /// New day: daily tasks reset. Missed days: one Streak Freeze per missed
  /// day keeps the streak; without enough freezes the streak resets.
  void rollover() {
    final next = _rolledOver(state, clock());
    if (!identical(next, state)) state = next;
  }

  static PlayerState _rolledOver(PlayerState s, DateTime now) {
    final today = dayKey(now);
    var out = s;
    if (s.dailyDay != today) {
      out = out.copyWith(dailyDone: 0, dailyDay: today);
    }
    final last = s.lastStreakDay;
    if (last != null && s.streak > 0) {
      final lastDate = DateTime.tryParse(last);
      if (lastDate != null) {
        final todayDate = DateTime(now.year, now.month, now.day);
        final gap = todayDate.difference(lastDate).inDays;
        final missed = gap - 1;
        if (missed > 0) {
          final freezes = s.inventory[ShopItem.streakFreeze] ?? 0;
          if (freezes >= missed) {
            final yesterday = todayDate.subtract(const Duration(days: 1));
            out = out.copyWith(
              inventory: {...s.inventory, ShopItem.streakFreeze: freezes - missed},
              lastStreakDay: dayKey(yesterday),
            );
          } else {
            out = PlayerState.fromJson({...out.toJson(), 'streak': 0, 'lastStreakDay': null});
          }
        }
      }
    }
    return out;
  }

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
    final today = dayKey(clock());
    var streak = state.streak;
    // First task of the day extends the streak (once per day).
    final extends_ = state.lastStreakDay != today;
    if (extends_) streak += 1;
    state = state.copyWith(
      dailyDone: done,
      dailyDay: today,
      lastStreakDay: extends_ ? today : null,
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

  static const maxNameLength = 20;

  /// Trimmed, at most [maxNameLength] characters; an empty name keeps the old one.
  void setUsername(String name) {
    final t = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return;
    state = state.copyWith(username: t.length > maxNameLength ? t.substring(0, maxNameLength) : t);
  }

  void setAvatar(int index) => state = state.copyWith(avatar: index);
}

final playerProvider =
    NotifierProvider<PlayerController, PlayerState>(PlayerController.new);
