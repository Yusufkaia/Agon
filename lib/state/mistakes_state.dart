import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/content.dart';
import '../data/models.dart';
import 'settings_state.dart';

/// Questions the player got wrong — feeds "Hatalarını Telafi Et".
/// Persisted on device (key [storageKey]).
class MistakesController extends Notifier<Set<String>> {
  static const storageKey = 'mistakes.v1';

  @override
  Set<String> build() {
    final prefs = ref.watch(sharedPrefsProvider);
    listenSelf((_, next) => prefs.setStringList(storageKey, next.toList()));
    return {...?prefs.getStringList(storageKey)};
  }

  void add(String id) => state = {...state, id};
  void remove(String id) => state = {...state}..remove(id);

  /// Ids of questions no longer in the content are skipped.
  List<TriviaQuestion> get questions =>
      [for (final id in state) ?Content.question(id)];
}

final mistakesProvider =
    NotifierProvider<MistakesController, Set<String>>(MistakesController.new);
