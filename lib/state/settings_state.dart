import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/haptics.dart';
import '../data/models.dart';

/// Overridden in `main()` with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'),
);

const supportedLocales = [Locale('tr'), Locale('en'), Locale('de')];

class AppSettings {
  const AppSettings({
    required this.locale,
    required this.arenaSports,
    required this.guessSports,
    this.showCompletedChapters = true,
    this.haptics = true,
  });

  final Locale locale;
  final Set<SportType> arenaSports;
  final Set<SportType> guessSports;
  final bool showCompletedChapters;
  final bool haptics;

  AppSettings copyWith({
    Locale? locale,
    Set<SportType>? arenaSports,
    Set<SportType>? guessSports,
    bool? showCompletedChapters,
    bool? haptics,
  }) =>
      AppSettings(
        locale: locale ?? this.locale,
        arenaSports: arenaSports ?? this.arenaSports,
        guessSports: guessSports ?? this.guessSports,
        showCompletedChapters: showCompletedChapters ?? this.showCompletedChapters,
        haptics: haptics ?? this.haptics,
      );
}

/// Persisted user preferences.
class SettingsController extends Notifier<AppSettings> {
  static const _kLocale = 'settings.locale';
  static const _kArena = 'settings.arenaSports';
  static const _kGuess = 'settings.guessSports';
  static const _kShowDone = 'settings.showCompletedChapters';
  static const _kHaptics = 'settings.haptics';

  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    Set<SportType> sports(String key) {
      final raw = p.getStringList(key);
      final parsed = raw?.map(SportType.byName).whereType<SportType>().toSet();
      return (parsed == null || parsed.isEmpty) ? SportType.values.toSet() : parsed;
    }

    final code = p.getString(_kLocale) ?? _deviceLocale();
    final s = AppSettings(
      locale: Locale(code),
      arenaSports: sports(_kArena),
      guessSports: sports(_kGuess),
      showCompletedChapters: p.getBool(_kShowDone) ?? true,
      haptics: p.getBool(_kHaptics) ?? true,
    );
    Haptics.enabled = s.haptics;
    return s;
  }

  static String _deviceLocale() {
    final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return supportedLocales.any((l) => l.languageCode == code) ? code : 'tr';
  }

  void setLocale(Locale locale) {
    _prefs.setString(_kLocale, locale.languageCode);
    state = state.copyWith(locale: locale);
  }

  /// Returns false when the change would leave no sport selected.
  bool setArenaSports(Set<SportType> sports) {
    if (sports.isEmpty) return false;
    _prefs.setStringList(_kArena, sports.map((s) => s.name).toList());
    state = state.copyWith(arenaSports: sports);
    return true;
  }

  bool setGuessSports(Set<SportType> sports) {
    if (sports.isEmpty) return false;
    _prefs.setStringList(_kGuess, sports.map((s) => s.name).toList());
    state = state.copyWith(guessSports: sports);
    return true;
  }

  void setShowCompletedChapters(bool v) {
    _prefs.setBool(_kShowDone, v);
    state = state.copyWith(showCompletedChapters: v);
  }

  void setHaptics(bool v) {
    _prefs.setBool(_kHaptics, v);
    Haptics.enabled = v;
    state = state.copyWith(haptics: v);
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
