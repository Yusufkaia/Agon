import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/ios_ui.dart';
import 'core/theme/app_theme.dart';
import 'core/firebase_bootstrap.dart';
import 'data/analysis_models.dart';
import 'data/content.dart';
import 'data/image_credits.dart';
import 'features/analysis/analysis_videos.dart';
import 'features/shell/main_shell.dart';
import 'l10n/app_localizations.dart';
import 'state/settings_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final prefs = await SharedPreferences.getInstance();
  await ImageCredits.load();
  await Content.load();
  await AnalysisCatalog.load();
  await AnalysisVideos.init();
  await FirebaseBootstrap.init();
  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const AgonApp(),
  ));
}

class AgonApp extends ConsumerWidget {
  const AgonApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(settingsProvider.select((s) => s.locale));
    // Game content follows the app language (falls back to Turkish).
    Content.setLanguage(locale.languageCode);
    return MaterialApp(
      title: 'Agon',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      // material_ui / cupertino_ui ship their own localizations; the
      // generated list still points at the deprecated flutter_localizations
      // ones, which material_ui widgets (bottom sheets, text fields) ignore.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      navigatorObservers: [appRouteObserver],
      home: const MainShell(),
    );
  }
}
