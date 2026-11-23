import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Starts Firebase if the project is configured (lib/firebase_options.dart from
/// `flutterfire configure`). Never throws: without Firebase the app keeps working
/// and AI Analiz falls back to on-device sample reports.
abstract final class FirebaseBootstrap {
  static bool _ready = false;
  static bool get ready => _ready;

  static const _debugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');

  static Future<void> init() async {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      await FirebaseAppCheck.instance.activate(
        // Simulator / debug builds use a debug token registered in the Firebase console.
        // The token comes from `--dart-define-from-file=.dev/app_check.json` (gitignored,
        // created by tool/app_check_debug_token.sh); without it the SDK prints a new one.
        providerApple: kDebugMode
            ? AppleDebugProvider(debugToken: _debugToken.isEmpty ? null : _debugToken)
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
      _ready = true;
    } on Object catch (e) {
      debugPrint('Firebase off: $e');
      _ready = false;
    }
  }
}
