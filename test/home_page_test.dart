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
BoardgameCompanionApp app([Store? store, VersionStatus? version]) {
  final s = store ?? MemoryStore();
  return BoardgameCompanionApp(
    language: LanguageSetting(s),
    store: s,
    version: Future.value(version),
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

  testWidgets('home answers after a swipe back whose end was missed', (
    tester,
  ) async {
    Future<void> swipe(String step, [double? progress]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.backGesture.name,
          SystemChannels.backGesture.codec.encodeMethodCall(
            MethodCall(
              step,
              progress == null
                  ? null
                  : {
                      'touchOffset': [5.0, 300.0],
                      'progress': progress,
                      'swipeEdge': 0,
                    },
            ),
          ),
          (_) {},
        );

    await tester.pumpWidget(app());
    await tester.ensureVisible(find.text('Scores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    // Android starts a swipe and never ends it, then a whole one.
    await swipe('startBackGesture', 0);
    await swipe('startBackGesture', 0);
    await swipe('updateBackGestureProgress', 0.4);
    await swipe('commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Summon the party'), findsNothing);

    await tester.ensureVisible(find.text('Dice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dice'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
  });

  testWidgets(
    'a drag from the edge goes back to the home screen',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.ensureVisible(find.text('Scores'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scores'));
      await tester.pumpAndSettle();
      expect(find.text('Summon the party'), findsOneWidget);
      await tester.dragFrom(const Offset(1, 300), const Offset(700, 0));
      await tester.pumpAndSettle();
      expect(find.text('Summon the party'), findsNothing);
      expect(find.text('Dice'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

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
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Français'),
      );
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
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Français'),
      );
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

  testWidgets('has readable text, and buttons easy to tap', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(null, const VersionStatus('0.4.0', checked: true)),
    );
    await tester.pump();
    await expectAccessible(tester, 'up to date');
    await tester.tap(find.byTooltip('Language'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'languages');
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'English'),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      app(null, const VersionStatus('0.4.0', newer: '0.5.0')),
    );
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'a new version');
  });

  testWidgets('opens the sand timer', (tester) async {
    await tester.pumpWidget(app());
    await tester.ensureVisible(find.text('Sand timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sand timer'));
    await tester.pumpAndSettle();
    expect(find.text('Tap the hourglass to start or pause'), findsOneWidget);
  });

  group('version line', () {
    const outdated = VersionStatus('0.4.0', newer: '0.5.0', checked: true);

    /// A phone, upright: the tools and the line fit without scrolling.
    void phone(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
    }

    testWidgets('none off Android', (tester) async {
      phone(tester);
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.textContaining('Version'), findsNothing);
    });

    testWidgets('quiet when up to date, or when GitHub did not answer', (
      tester,
    ) async {
      phone(tester);
      await tester.pumpWidget(
        app(null, const VersionStatus('0.4.0', checked: true)),
      );
      await tester.pump();
      expect(find.text('Version 0.4.0 · Up to date'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);

      await tester.pumpWidget(app(null, const VersionStatus('0.4.0')));
      await tester.pump();
      expect(find.text('Version 0.4.0'), findsOneWidget);
    });

    testWidgets('a button opens the page of a newer version', (tester) async {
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
      phone(tester);
      await tester.pumpWidget(app(null, outdated));
      await tester.pump();
      final button = find.widgetWithText(
        FilledButton,
        'New version 0.5.0 · Update',
      );
      expect(button, findsOneWidget);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      // At the bottom, below the tools.
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(tester.getBottomLeft(find.text('Sand timer')).dy),
      );

      await tester.tap(button);
      await tester.pump();
      expect(opened, [Update.page]);
    });

    testWidgets('stays above the navigation bar', (tester) async {
      // 360 × 800 dp, edge to edge, with a 48 dp navigation bar below.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(bottom: 144);
      addTearDown(tester.view.reset);
      const safeBottom = 800 - 48;

      await tester.pumpWidget(app(null, outdated));
      await tester.pump();
      final button = find.widgetWithText(
        FilledButton,
        'New version 0.5.0 · Update',
      );
      expect(tester.getBottomLeft(button).dy, lessThanOrEqualTo(safeBottom));

      await tester.pumpWidget(
        app(null, const VersionStatus('0.4.0', checked: true)),
      );
      await tester.pump();
      expect(
        tester.getBottomLeft(find.text('Version 0.4.0 · Up to date')).dy,
        lessThanOrEqualTo(safeBottom),
      );
    });

    testWidgets('on its side with large text, all scrolls into view', (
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
      await tester.pumpWidget(app(null, outdated));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final screen = Offset.zero & tester.view.physicalSize / 2.6;

      for (final text in [
        'Premier joueur',
        'Nouvelle version 0.5.0 · Mettre à jour',
      ]) {
        final found = find.text(text);
        await tester.scrollUntilVisible(found, 100);
        await tester.pumpAndSettle();
        final box = tester.getRect(found);
        expect(screen.contains(box.topLeft), isTrue, reason: '$text $box');
        expect(screen.contains(box.bottomRight), isTrue, reason: '$text $box');
      }

      await tester.scrollUntilVisible(find.text('Premier joueur'), -100);
      await tester.ensureVisible(find.text('Premier joueur'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Premier joueur'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FirstPlayerPage), findsOneWidget);
    });

    testWidgets('in French, with large text, on a small phone', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(832, 1476);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(null, outdated));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.text('Nouvelle version 0.5.0 · Mettre à jour'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        app(null, const VersionStatus('0.4.0', checked: true)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Version 0.4.0 · À jour'), findsOneWidget);

      await tester.pumpWidget(app(null, const VersionStatus('0.4.0')));
      await tester.pump();
      expect(find.text('Version 0.4.0'), findsOneWidget);
    });
  });
}
