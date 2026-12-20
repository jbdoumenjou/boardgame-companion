import 'package:material_ui/material_ui.dart';

/// Where the language choice is kept: the saved code, and how to save one.
typedef LanguageStore = ({
  String? saved,
  Future<void> Function(String code) save,
});

/// The language chosen in the app, or null to follow the phone.
///
/// Storage comes as a [LanguageStore], so that only `main.dart` depends on
/// the plugin and tests need no fake platform. A broken storage never stops
/// the app: it follows the phone, and a choice lasts until the app closes.
class LanguageSetting extends ValueNotifier<Locale?> {
  LanguageSetting({String? saved, this._save})
    : super(saved == null ? null : Locale(saved));

  final Future<void> Function(String code)? _save;

  /// Opens the store with [open]; if that fails, follows the phone.
  static Future<LanguageSetting> open(
    Future<LanguageStore> Function() open,
  ) async {
    try {
      final store = await open();
      return LanguageSetting(saved: store.saved, save: store.save);
    } catch (error) {
      debugPrint('Language choice unavailable, following the phone: $error');
      return LanguageSetting();
    }
  }

  /// Switches to [locale] at once, then saves it; a failed save is only
  /// logged.
  Future<void> choose(Locale locale) async {
    value = locale;
    try {
      await _save?.call(locale.languageCode);
    } catch (error) {
      debugPrint('Language choice not saved: $error');
    }
  }
}
