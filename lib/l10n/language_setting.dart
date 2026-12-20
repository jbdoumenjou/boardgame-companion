import 'package:material_ui/material_ui.dart';

/// The language chosen in the app, or null to follow the phone.
///
/// Storage is given as two functions, so that only `main.dart` depends on
/// the plugin and tests need no fake storage.
class LanguageSetting extends ValueNotifier<Locale?> {
  LanguageSetting({String? saved, this._save})
    : super(saved == null ? null : Locale(saved));

  final void Function(String code)? _save;

  void choose(Locale locale) {
    value = locale;
    _save?.call(locale.languageCode);
  }
}
