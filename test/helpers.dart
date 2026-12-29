import 'package:boardgame_companion/l10n/strings.dart';
import 'package:boardgame_companion/main.dart';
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
  store: _PhoneStore(store ?? MemoryStore()),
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

/// The phone's setting that removes animations, until the end of the test.
void removeAnimations(WidgetTester tester, {bool on = true}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: on);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// What the only [T] on the screen draws, one text per call: two frames that
/// look the same give the same list.
List<String> drawn<T extends CustomPainter>(WidgetTester tester) {
  final found = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is T,
  );
  return drawnBy(
    tester.widget<CustomPaint>(found).painter!,
    tester.getSize(found),
  );
}

/// What [painter] draws, like [drawn].
List<String> drawnBy(CustomPainter painter, Size size) {
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, size);
  return [
    for (final RecordedInvocation(:invocation) in canvas.invocations)
      [
        invocation.memberName,
        for (final argument in invocation.positionalArguments)
          switch (argument) {
            Path() => argument.getBounds(),
            Paint() => (argument.color, argument.strokeWidth),
            _ => argument,
          },
      ].join(' '),
  ];
}

/// The phone's vibrations from now on.
List<String> vibrations(WidgetTester tester) {
  final felt = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      felt.add('${call.arguments}'.split('.').last);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return felt;
}

/// [_store], refusing like the phone's storage any key that is not in
/// [storeKeys].
class _PhoneStore extends Store {
  _PhoneStore(this._store);

  final Store _store;

  String _known(String key) => storeKeys.contains(key)
      ? key
      : throw ArgumentError('$key is missing from storeKeys');

  @override
  String? read(String key) => _store.read(_known(key));

  @override
  Future<void> write(String key, String value) =>
      _store.write(_known(key), value);

  @override
  Future<void> remove(String key) => _store.remove(_known(key));
}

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

/// A store whose [unreadable] key holds something else than a text.
class UnreadableStore extends MemoryStore {
  UnreadableStore(this.unreadable);

  final String unreadable;

  @override
  String? read(String key) =>
      key == unreadable ? throw TypeError() : super.read(key);
}
