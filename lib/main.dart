import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'l10n/language_setting.dart';

const _languageKey = 'language';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = await LanguageSetting.open(() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {_languageKey},
      ),
    );
    return (
      saved: prefs.getString(_languageKey),
      save: (String code) => prefs.setString(_languageKey, code),
    );
  });
  runApp(BoardgameCompanionApp(language: language));
}
