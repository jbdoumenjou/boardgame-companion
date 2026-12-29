import 'package:material_ui/material_ui.dart';

import 'features/home/home_page.dart';
import 'l10n/language_setting.dart';
import 'l10n/strings.dart';
import 'shared/store.dart';
import 'shared/update.dart';

class BoardgameCompanionApp extends StatelessWidget {
  const BoardgameCompanionApp({
    super.key,
    required this.language,
    required this.store,
    this.version,
  });

  final LanguageSetting language;
  final Store store;

  /// The app's version and whether a newer one is out, once known.
  final Future<VersionStatus?>? version;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: ValueListenableBuilder(
        valueListenable: language,
        builder: (context, locale, _) => _app(locale),
      ),
    );
  }

  Widget _app(Locale? locale) {
    return MaterialApp(
      title: 'Boardgame Companion',
      // Null follows the phone: French on a French phone, English otherwise.
      locale: locale,
      supportedLocales: Strings.supportedLocales,
      localizationsDelegates: [
        Strings.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        // Not Android's default, which follows the finger as it swipes back:
        // when it misses the end of a swipe, the home screen ignores every
        // touch.
        pageTransitionsTheme: PageTransitionsTheme(
          builders: {
            ...const PageTransitionsTheme().builders,
            TargetPlatform.android: const FadeForwardsPageTransitionsBuilder(),
          },
        ),
      ),
      home: HomePage(language: language, version: version),
    );
  }
}
