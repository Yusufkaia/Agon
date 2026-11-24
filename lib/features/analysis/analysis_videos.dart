import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Local copies of analysed videos live in `<Documents>/analysis`.
///
/// iOS moves the app container to a new path on every app update, so an absolute
/// path saved with a report goes stale. Reports keep the path they were saved with
/// (older data stays readable); [resolve] finds the file by name in today's folder.
abstract final class AnalysisVideos {
  static String? _dir;

  /// Call once at start-up, before any report screen opens.
  static Future<void> init() async {
    try {
      _dir = '${(await getApplicationDocumentsDirectory()).path}/analysis';
    } catch (_) {
      _dir = null; // tests / platforms without a documents directory
    }
  }

  @visibleForTesting
  static set directoryForTest(String? dir) => _dir = dir;

  /// The current location of [stored], or null when the video is gone.
  static String? resolve(String? stored) {
    if (stored == null || stored.isEmpty) return null;
    if (File(stored).existsSync()) return stored;
    final dir = _dir;
    if (dir == null) return null;
    final moved = '$dir/${stored.split('/').last}';
    return File(moved).existsSync() ? moved : null;
  }
}
