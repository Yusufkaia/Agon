import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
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
        // Android: Play Integrity only works for apps installed from Google Play. A
        // side-loaded APK (course submission, docs/android/) carries a debug token from
        // `--dart-define-from-file=.dev/android_app_check.json` (gitignored, revocable
        // in the Firebase console); without one it falls back to Play Integrity.
        providerAndroid: _debugToken.isNotEmpty
            ? AndroidDebugProvider(debugToken: _debugToken)
            : const AndroidPlayIntegrityProvider(),
      );
      _ready = true;
      // Attest early, so the first server call does not pay for it.
      unawaited(ensureAppCheck());
    } on Object catch (e) {
      debugPrint('Firebase off: $e');
      _ready = false;
    }
  }

  static Future<bool>? _appCheck;

  /// Gets an App Check token, retrying a few times.
  ///
  /// On a fresh install the first App Attest exchange often fails on Firebase's side
  /// (HTTP 500 from `exchangeAppAttestAttestation`); the next attempt succeeds. Without
  /// a retry, the SDK would send a placeholder token and every function would reject it.
  /// Concurrent callers share one attempt; a success is cached, a failure is not.
  static Future<bool> ensureAppCheck({bool refresh = false}) {
    if (!_ready) return Future.value(false);
    if (refresh) _appCheck = null;
    return _appCheck ??= _attest().then((ok) {
      if (!ok) _appCheck = null;
      return ok;
    });
  }

  static Future<bool> _attest() async {
    const waits = [Duration.zero, Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 4)];
    for (final w in waits) {
      if (w > Duration.zero) await Future<void>.delayed(w);
      try {
        final t = await FirebaseAppCheck.instance.getToken();
        if (t != null && t.split('.').length == 3) return true;
      } on Object catch (e) {
        debugPrint('App Check attempt failed: $e');
      }
    }
    return false;
  }

  /// Calls a callable function with a valid App Check token. If the server still rejects
  /// the token (`unauthenticated`), the token is refreshed and the call is sent once more.
  static Future<Map<String, dynamic>> call(
    String name,
    Map<String, Object?> body, {
    required String region,
    required Duration timeout,
  }) async {
    Future<Map<String, dynamic>> send() async {
      final r = await FirebaseFunctions.instanceFor(region: region)
          .httpsCallable(name, options: HttpsCallableOptions(timeout: timeout))
          .call<Map<String, dynamic>>(body);
      return Map<String, dynamic>.from(r.data);
    }

    await ensureAppCheck();
    try {
      return await send();
    } on FirebaseFunctionsException catch (e) {
      if (e.code != 'unauthenticated') rethrow;
      if (!await ensureAppCheck(refresh: true)) rethrow;
      return send();
    }
  }
}
