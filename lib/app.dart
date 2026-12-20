import 'package:material_ui/material_ui.dart';

import 'features/home/home_page.dart';
import 'l10n/language_setting.dart';
import 'l10n/strings.dart';

class BoardgameCompanionApp extends StatelessWidget {
  const BoardgameCompanionApp({super.key, required this.language});

  final LanguageSetting language;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: language,
      builder: (context, locale, _) => _app(locale),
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
      ),
      home: HomePage(language: language),
    );
  }
}
