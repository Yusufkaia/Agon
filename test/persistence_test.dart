import 'package:agon/data/models.dart';
import 'package:agon/state/history_state.dart';
import 'package:agon/state/mistakes_state.dart';
import 'package:agon/state/player_state.dart';
import 'package:agon/state/settings_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<ProviderContainer> _container() async {
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUpAll(loadBundledContent);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PlayerController.clock = () => DateTime(2026, 11, 18, 10);
  });
  tearDown(() => PlayerController.clock = DateTime.now);

  test('progress survives an app restart', () async {
    final a = await _container();
    final p = a.read(playerProvider.notifier)
      ..addReward(stars: 40, xp: 130)
      ..completeBonus('ch1-b0', correct: true)
      ..openStage('ch1-s1')
      ..completeDailyTask()
      ..buy(ShopItem.streakFreeze);
    p.unlockDetailedRead('ch1-s1', free: true);
    a.read(mistakesProvider.notifier).add('ucl1');
    a.read(quizHistoryProvider.notifier).add(QuizRecord(
          title: 'Test',
          sport: SportType.tennis,
          correct: 3,
          total: 4,
          stars: 10,
          playedAt: DateTime(2026, 11, 18, 9),
        ));
    final before = a.read(playerProvider);
    await Future<void>.delayed(Duration.zero);

    final b = await _container(); // fresh container = app restart, same storage
    final after = b.read(playerProvider);
    expect(after.toJson(), before.toJson());
    expect(after.keys, 1);
    expect(after.inventory[ShopItem.streakFreeze], 1);
    expect(after.readStages, contains('ch1-s1'));
    expect(b.read(mistakesProvider), {'ucl1'});
    expect(b.read(quizHistoryProvider).single.sport, SportType.tennis);
  });

  test('corrupt storage falls back to a fresh profile instead of crashing', () async {
    SharedPreferences.setMockInitialValues({
      PlayerController.storageKey: '{not json',
      QuizHistoryController.storageKey: '[{"bad": true}]',
    });
    final c = await _container();
    expect(c.read(playerProvider).stars, 0);
    expect(c.read(quizHistoryProvider), isEmpty);
  });

  group('daily rollover', () {
    Future<ProviderContainer> dayOne() async {
      final c = await _container();
      final p = c.read(playerProvider.notifier);
      for (var i = 0; i < 3; i++) {
        p.completeDailyTask();
      }
      expect(c.read(playerProvider).streak, 1);
      expect(c.read(playerProvider).dailyDone, 3);
      return c;
    }

    test('next day: tasks reset, streak kept and extended once', () async {
      final c = await dayOne();
      PlayerController.clock = () => DateTime(2026, 11, 19, 8);
      final p = c.read(playerProvider.notifier)..rollover();
      expect(c.read(playerProvider).dailyDone, 0);
      p
        ..completeDailyTask()
        ..completeDailyTask();
      expect(c.read(playerProvider).streak, 2);
    });

    test('missed a day without a freeze: streak resets', () async {
      final c = await dayOne();
      PlayerController.clock = () => DateTime(2026, 11, 20, 8);
      c.read(playerProvider.notifier).rollover();
      expect(c.read(playerProvider).streak, 0);
      expect(c.read(playerProvider).longestStreak, 1);
    });

    test('missed a day with a freeze: freeze is spent, streak kept', () async {
      final c = await dayOne();
      c.read(playerProvider.notifier)
        ..addReward(stars: 100)
        ..buy(ShopItem.streakFreeze);
      PlayerController.clock = () => DateTime(2026, 11, 20, 8);
      c.read(playerProvider.notifier)
        ..rollover()
        ..completeDailyTask();
      final s = c.read(playerProvider);
      expect(s.inventory[ShopItem.streakFreeze], 0);
      expect(s.streak, 2);
    });

    test('all three daily tasks earn a key', () async {
      final c = await dayOne();
      expect(c.read(playerProvider).keys, 1);
    });
  });
}
