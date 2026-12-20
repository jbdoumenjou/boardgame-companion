import 'package:material_ui/material_ui.dart';

import '../shared/store.dart';

/// The language chosen in the app, or null to follow the phone. Kept in a
/// [Store]; a failed save is logged and the choice lasts until the app
/// closes.
class LanguageSetting extends ValueNotifier<Locale?> {
  LanguageSetting(this._store) : super(_saved(_store));

  static const key = 'language';

  final Store _store;

  static Locale? _saved(Store store) {
    final code = store.read(key);
    return code == null ? null : Locale(code);
  }

  /// Switches to [locale] at once, then saves it.
  Future<void> choose(Locale locale) async {
    value = locale;
    await _store.tryWrite(key, locale.languageCode);
  }
}
