import 'package:boardgame_companion/app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:boardgame_companion/l10n/language_setting.dart';
import 'package:boardgame_companion/shared/store.dart';

import 'helpers.dart';

/// The app over [store], as `main.dart` builds it.
BoardgameCompanionApp app([Store? store]) {
  final s = store ?? MemoryStore();
  return BoardgameCompanionApp(language: LanguageSetting(s), store: s);
}

void main() {
  testWidgets('opens the first player tool and comes back', (tester) async {
    await tester.pumpWidget(app());

    await tester.tap(find.text('First player'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('Every player puts a finger on the screen'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Boardgame Companion'), findsOneWidget);
    expect(find.text('Every player puts a finger on the screen'), findsNothing);
  });

  testWidgets('opens the dice tool', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('Dice'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
  });

  group('language', () {
    testWidgets('follows the phone by default', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(app());
      expect(find.text('Premier joueur'), findsOneWidget);
      expect(find.text('Dés'), findsOneWidget);
    });

    testWidgets('a phone in another language gets English', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(app());
      expect(find.text('First player'), findsOneWidget);
    });

    testWidgets('can be switched from the home screen, and is saved', (
      tester,
    ) async {
      final store = MemoryStore();
      await tester.pumpWidget(app(store));
      expect(find.text('First player'), findsOneWidget);

      await tester.tap(find.byTooltip('Language'));
      await tester.pumpAndSettle();
      // The current language is ticked.
      expect(
        tester
            .widget<CheckedPopupMenuItem<String>>(
              find.widgetWithText(CheckedPopupMenuItem<String>, 'English'),
            )
            .checked,
        isTrue,
      );
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();

      expect(store.read(LanguageSetting.key), 'fr');
      expect(find.text('Premier joueur'), findsOneWidget);
      expect(find.byTooltip('Langue'), findsOneWidget);

      // Tools open in the chosen language.
      await tester.tap(find.text('Dés'));
      await tester.pumpAndSettle();
      expect(
        find.text('Choisissez vos dés, puis touchez Lancer'),
        findsOneWidget,
      );
    });

    testWidgets('starts in the saved language', (tester) async {
      await tester.pumpWidget(app(MemoryStore({LanguageSetting.key: 'fr'})));
      expect(find.text('Premier joueur'), findsOneWidget);
    });

    testWidgets('a broken storage still reaches home, in the phone language', (
      tester,
    ) async {
      final store = await Store.open(
        () async => throw PlatformException(code: 'broken'),
      );
      await tester.pumpWidget(app(store));
      expect(find.text('First player'), findsOneWidget);
      expect(find.text('Dice'), findsOneWidget);
    });

    testWidgets('a failed save still switches the language', (tester) async {
      await tester.pumpWidget(app(FullStore()));
      await tester.tap(find.byTooltip('Language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Premier joueur'), findsOneWidget);
    });
  });

  testWidgets('opens the score tool', (tester) async {
    await tester.pumpWidget(app());
    await tester.ensureVisible(find.text('Scores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    expect(find.text('Summon the party'), findsOneWidget);
  });

  testWidgets('opens the sand timer', (tester) async {
    await tester.pumpWidget(app());
    await tester.ensureVisible(find.text('Sand timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sand timer'));
    await tester.pumpAndSettle();
    expect(find.text('Tap the hourglass to start or pause'), findsOneWidget);
  });
}
