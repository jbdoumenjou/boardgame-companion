import 'package:boardgame_companion/app.dart';
import 'package:boardgame_companion/features/first_player/first_player_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:boardgame_companion/l10n/language_setting.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:boardgame_companion/shared/update.dart';

import 'helpers.dart';

/// The app over [store], as `main.dart` builds it.
BoardgameCompanionApp app([Store? store, Future<String?>? newVersion]) {
  final s = store ?? MemoryStore();
  return BoardgameCompanionApp(
    language: LanguageSetting(s),
    store: s,
    newVersion: newVersion,
  );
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

  group('new version banner', () {
    testWidgets('none when up to date', (tester) async {
      await tester.pumpWidget(app(null, Future.value()));
      await tester.pump();
      expect(find.byType(MaterialBanner), findsNothing);
    });

    testWidgets('says a new version is out and opens its page', (tester) async {
      final opened = <Object?>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(Update.channel, (call) async {
        opened.add(call.arguments);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(Update.channel, null),
      );
      await tester.pumpWidget(app(null, Future.value('0.5.0')));
      await tester.pump();
      expect(find.text('Version 0.5.0 is out!'), findsOneWidget);

      await tester.tap(find.text('Update'));
      await tester.pump();
      expect(opened, [Update.page]);
    });

    testWidgets('Later hides it, and the tools stay', (tester) async {
      await tester.pumpWidget(app(null, Future.value('0.5.0')));
      await tester.pump();
      await tester.tap(find.text('Later'));
      await tester.pump();
      expect(find.byType(MaterialBanner), findsNothing);
      expect(find.text('Dice'), findsOneWidget);
    });

    testWidgets('on its side with large text, the tools scroll in full', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(1476, 832);
      tester.view.devicePixelRatio = 2.6;
      tester.view.padding = const FakeViewPadding(top: 62, bottom: 62);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(null, Future.value('0.5.0')));
      await tester.pump();

      final label = find.text('Premier joueur');
      await tester.ensureVisible(label);
      await tester.pumpAndSettle();
      final screen = Offset.zero & tester.view.physicalSize / 2.6;
      final box = tester.getRect(label);
      expect(screen.contains(box.topLeft), isTrue, reason: '$box');
      expect(screen.contains(box.bottomRight), isTrue, reason: '$box');

      await tester.tap(label);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FirstPlayerPage), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      // Still there, above: Later was not tapped.
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 1000),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.byType(MaterialBanner), findsOneWidget);
    });

    testWidgets('Later holds across a language change and a tool', (
      tester,
    ) async {
      await tester.pumpWidget(app(null, Future.value('0.5.0')));
      await tester.pump();
      await tester.tap(find.text('Later'));
      await tester.pump();

      await tester.tap(find.byTooltip('Language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();
      expect(find.text('Dés'), findsOneWidget);
      await tester.tap(find.text('Dés'));
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.byType(MaterialBanner), findsNothing);
    });

    testWidgets('in French, with large text, on a small phone', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(832, 1476);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(null, Future.value('0.5.0')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('La version 0.5.0 est sortie\u00A0!'), findsOneWidget);
      expect(find.text('Mettre à jour'), findsOneWidget);
      expect(find.text('Plus tard'), findsOneWidget);
    });
  });
}
