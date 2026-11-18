import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/content.dart';
import '../data/models.dart';

/// Questions the player got wrong — feeds "Hatalarını Telafi Et".
class MistakesController extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void add(String id) => state = {...state, id};
  void remove(String id) => state = {...state}..remove(id);

  List<TriviaQuestion> get questions =>
      Content.allQuestions.where((q) => state.contains(q.id)).toList();
}

final mistakesProvider =
    NotifierProvider<MistakesController, Set<String>>(MistakesController.new);
