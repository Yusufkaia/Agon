import 'dart:io';

import 'package:agon/data/analysis_models.dart';
import 'package:agon/data/content.dart';
import 'package:agon/data/image_credits.dart';

/// Loads the bundled JSON content straight from disk for tests.
void loadBundledContent() {
  Content.loadJson(
    chapters: File(Content.chaptersPath).readAsStringSync(),
    questions: File(Content.questionsPath).readAsStringSync(),
    quizzes: File(Content.quizzesPath).readAsStringSync(),
  );
  ImageCredits.loadJson(File(ImageCredits.manifestPath).readAsStringSync());
  AnalysisCatalog.loadJson(File('assets/content/analysis_skills.json').readAsStringSync());
}
