import 'package:boardgame_companion/l10n/strings.dart';
import 'package:material_ui/material_ui.dart';

/// An app around [home] with the app's texts, in English unless [locale]
/// says otherwise.
Widget localized(Widget home, {Locale locale = const Locale('en')}) =>
    MaterialApp(
      locale: locale,
      supportedLocales: Strings.supportedLocales,
      localizationsDelegates: [
        Strings.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: home,
    );
