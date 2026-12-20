import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'l10n/language_setting.dart';

const _languageKey = 'language';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {_languageKey},
    ),
  );
  runApp(
    BoardgameCompanionApp(
      language: LanguageSetting(
        saved: prefs.getString(_languageKey),
        save: (code) => prefs.setString(_languageKey, code),
      ),
    ),
  );
}
