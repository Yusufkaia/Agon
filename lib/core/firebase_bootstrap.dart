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

  static Future<void> init() async {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      await FirebaseAppCheck.instance.activate(
        // Simulator / debug builds use a debug token registered in the Firebase console.
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
      _ready = true;
    } on Object catch (e) {
      debugPrint('Firebase off: $e');
      _ready = false;
    }
  }
}
