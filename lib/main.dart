import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'features/dice/dice_page.dart';
import 'features/first_player/first_player_page.dart';
import 'features/score/score_page.dart';
import 'features/timer/timer_page.dart';
import 'l10n/language_setting.dart';
import 'shared/store.dart';
import 'shared/update.dart';

/// Everything the app may keep. The phone's storage throws on any other key,
/// so a new setting must be listed here.
const storeKeys = {
  LanguageSetting.key,
  ...ScorePage.keys,
  TimerPage.musicKey,
  TimerPage.secondsKey,
  DicePage.soundKey,
  DicePage.diceKey,
  FirstPlayerPage.orderKey,
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open(() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: storeKeys,
      ),
    );
    return _PrefsStore(prefs);
  });
  runApp(
    BoardgameCompanionApp(
      language: LanguageSetting(store),
      store: store,
      // Asked once per start; quiet when offline.
      version: Update().check(),
    ),
  );
}

class _PrefsStore extends Store {
  _PrefsStore(this._prefs);

  final SharedPreferencesWithCache _prefs;

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}
