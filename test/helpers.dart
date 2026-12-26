import 'package:boardgame_companion/l10n/strings.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An app around [home] with the app's texts, in English unless [locale]
/// says otherwise, and [store] (empty by default) for screens that keep
/// things.
Widget localized(
  Widget home, {
  Locale locale = const Locale('en'),
  Store? store,
}) => StoreScope(
  store: store ?? MemoryStore(),
  child: MaterialApp(
    locale: locale,
    supportedLocales: Strings.supportedLocales,
    localizationsDelegates: [
      Strings.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
  ),
);

/// Checks what [screen] shows now: readable text, and buttons that are big
/// enough and named for screen readers.
Future<void> expectAccessible(WidgetTester tester, String screen) async {
  for (final guideline in [
    textContrastGuideline,
    androidTapTargetGuideline,
    labeledTapTargetGuideline,
  ]) {
    await expectLater(tester, meetsGuideline(guideline), reason: screen);
  }
}

/// What the screen asks screen readers to read aloud by themselves.
List<String> readAloud() => [
  for (final node
      in find.semantics
          .byPredicate((node) => node.flagsCollection.isLiveRegion)
          .evaluate())
    node.label,
];

/// A storage that reads [values] but fails every write, like a full disk.
class FullStore extends MemoryStore {
  FullStore([super.values]);

  @override
  Future<void> write(String key, String value) async =>
      throw PlatformException(code: 'full');

  @override
  Future<void> remove(String key) async =>
      throw PlatformException(code: 'full');
}
