import 'package:boardgame_companion/features/score/games.dart';
import 'package:boardgame_companion/features/score/past_quests.dart';
import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:boardgame_companion/features/score/score_page.dart';
import 'package:boardgame_companion/l10n/strings.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// A 7 Wonders quest of [names], with the points of the first categories.
ScoreGame wonders(List<String> names, [List<List<int>> counted = const []]) {
  final game = ScoreGame(
    players: [
      for (final (i, name) in names.indexed) Player(name: name, cat: i),
    ],
    known: KnownGame.sevenWonders,
    rounds: KnownGame.sevenWonders.rounds,
  );
  counted.forEach(game.fileRound);
  return game;
}

const all = [
  [10, -3],
  [2, 5],
  [10, 7],
  [16, 21],
  [13, 21],
  [5, 3],
  [7, 0],
];

ScoreGame saved(Store store) =>
    ScoreGame.fromJson(store.read(ScorePage.gameKey)!);

Future<Store> open(
  WidgetTester tester, {
  ScoreGame? game,
  Store? store,
  Locale locale = const Locale('en'),
  Size size = const Size(415, 900),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  store ??= MemoryStore({if (game != null) ScorePage.gameKey: game.toJson()});
  await tester.pumpWidget(
    localized(
      ScorePage(key: UniqueKey()),
      store: store,
      locale: locale,
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder field(String hero) => find.widgetWithText(TextField, hero);

Finder button(String text) => find.widgetWithText(FilledButton, text);

/// What a screen reader says of the row of [category].
String row(WidgetTester tester, String category) =>
    tester.getSemantics(find.bySemanticsLabel(RegExp('^$category'))).label;

/// Types the points of Léa and Tom.
Future<void> type(WidgetTester tester, List<int> points) async {
  await tester.enterText(field('Léa'), '${points[0]}');
  await tester.enterText(field('Tom'), '${points[1]}');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an iPhone, without a minus key, has a button for it', (
    tester,
  ) async {
    final store = await open(tester, game: wonders(['Léa', 'Tom']));
    await tap(tester, button('Enter the points'));
    final sign = find.byTooltip('Plus or minus for Tom');
    await expectAccessible(tester, 'plus or minus');

    // Before the digits, as on paper, with the keyboard ready for them.
    await tester.tap(sign);
    await tester.pump();
    expect(find.widgetWithText(TextField, '-'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(button('Next: Treasury')).onPressed,
      isNull,
    );
    tester.testTextInput.enterText('-3');
    await tester.pump();

    // Or after them, and back.
    await tester.tap(sign);
    await tester.pump();
    expect(find.widgetWithText(TextField, '-3'), findsNothing);
    await tester.tap(sign);
    await tester.pump();
    await tap(tester, button('Next: Treasury'));
    expect(saved(store).sheet, [
      [0, -3],
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('an Android phone has a minus key, and no button', (
    tester,
  ) async {
    await open(tester, game: wonders(['Léa', 'Tom']));
    await tap(tester, button('Enter the points'));
    expect(field('Tom'), findsOneWidget);
    expect(find.byTooltip('Plus or minus for Tom'), findsNothing);
  });

  testWidgets('7 Wonders: from the list to the records', (tester) async {
    final store = await open(tester);
    for (final name in ['Léa', 'Tom']) {
      await tester.enterText(
        find.widgetWithText(TextField, 'Player name'),
        name,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    await tap(tester, find.text('Another game'));
    await tester.tap(find.text('7 Wonders').last);
    await tester.pumpAndSettle();
    expect(find.text('Highest wins · 7 categories'), findsOneWidget);
    // Nothing to set: the categories are the game's.
    expect(find.text('Edit'), findsNothing);
    await tap(tester, find.text('Begin the quest'));
    expect(find.text('7 Wonders'), findsOneWidget);
    expect(find.text('Tap a row to correct it'), findsNothing);

    // One category after the other, without leaving the keyboard.
    await tap(tester, button('Enter the points'));
    final names = [
      for (final c in ScoreCategory.values)
        const EnglishStrings().categoryName(c),
    ];
    for (final (i, points) in all.indexed) {
      expect(find.text('${i + 1} of 7'), findsOneWidget);
      expect(readAloud().single, startsWith(names[i]));
      final first = tester.widget<TextField>(field('Léa'));
      expect(first.focusNode!.hasFocus, isTrue, reason: names[i]);
      expect(find.widgetWithText(TextField, '${points[0]}'), findsNothing);
      await type(tester, points);
      await tester.tap(
        button(i == 6 ? 'See the sheet' : 'Next: ${names[i + 1]}'),
      );
      await tester.pumpAndSettle();
      expect(saved(store).sheet, all.sublist(0, i + 1));
    }

    // The full sheet, to check before the end.
    expect(find.byType(TextField), findsNothing);
    expect(row(tester, 'Military'), 'Military, Léa 10, Tom -3');
    expect(row(tester, 'Total'), 'Total, Léa 63, Tom 54');
    expect(saved(store).finished, isFalse);
    await tap(tester, button('End the quest'));
    expect(find.text('Léa triumphs!'), findsOneWidget);

    // A mistake seen too late: back to the sheet, which corrects any row.
    expect(find.text('Undo the last change'), findsNothing);
    await tap(tester, find.text('Resume the quest'));
    await tap(tester, find.bySemanticsLabel(RegExp('^Treasury')));
    expect(find.widgetWithText(TextField, '5'), findsOneWidget);
    await tester.enterText(field('Tom'), '15');
    await tester.pump();
    await tap(tester, button('Save'));
    expect(row(tester, 'Treasury'), 'Treasury, Léa 2, Tom 15');
    expect(row(tester, 'Total'), 'Total, Léa 63, Tom 64');
    await tap(tester, button('End the quest'));
    expect(find.text('Tom triumphs!'), findsOneWidget);

    // On paper, the rows have their names, there and in the records.
    Future<void> sheetShown() async {
      for (final name in names) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Round 1'), findsNothing);
      expect(find.text('10'), findsNWidgets(2), reason: 'without a plus');
    }

    await tap(tester, find.text('Score sheet'));
    await sheetShown();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Rematch'));
    expect(saved(store).sheet, isEmpty);
    expect(button('Enter the points'), findsOneWidget);
    final past = PastQuests.fromJson(store.read(ScorePage.pastKey)!);
    expect(past.all.single.sheet[1], [2, 15]);
    await tap(tester, find.byIcon(Icons.more_vert));
    await tap(tester, find.text('New party'));
    await tap(tester, button('New party'));
    await tap(tester, find.text('Records'));
    await tap(tester, find.text('Tom 64 · Léa 63'));
    await sheetShown();
  });

  testWidgets('the points come back after closing the entry, or the app', (
    tester,
  ) async {
    final store = await open(
      tester,
      game: wonders(['Léa', 'Tom'], all.sublist(0, 2)),
    );
    expect(button('Continue: Wonder'), findsOneWidget);
    await tap(tester, button('Continue: Wonder'));
    await tester.enterText(field('Léa'), '10');
    await tester.pump();
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(saved(store).sheet, hasLength(2));
    await tester.pumpWidget(const SizedBox());
    await open(tester, store: store);

    // Correcting another row leaves them alone.
    await tap(tester, find.bySemanticsLabel(RegExp('^Military')));
    expect(find.text('1 of 7'), findsOneWidget);
    await type(tester, [1, 2]);
    await tap(tester, button('Save'));
    expect(saved(store).sheet, [
      [1, 2],
      [2, 5],
    ]);
    await tap(tester, find.bySemanticsLabel(RegExp('^Wonder')));
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, store: store);
    expect(row(tester, 'Military'), 'Military, Léa 1, Tom 2');
    expect(button('Continue: Wonder'), findsOneWidget);
    await tap(tester, button('Continue: Wonder'));
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);

    // Counted, they are not in the next category.
    await tap(tester, button('Next: Civilian'));
    await tester.pumpWidget(const SizedBox());
    await open(tester, store: store);
    await tap(tester, button('Continue: Civilian'));
    expect(find.widgetWithText(TextField, '10'), findsNothing);
  });

  testWidgets('what to count is written in light on dark', (tester) async {
    await open(tester, game: wonders(['Léa', 'Tom']));
    await tap(tester, button('Enter the points'));
    for (final text in ['Military', '1 of 7', 'Victory tokens']) {
      final shown = tester.renderObject<RenderParagraph>(
        find.textContaining(text).last,
      );
      final color = shown.text.style!.color!;
      expect(color.computeLuminance(), greaterThan(0.5), reason: text);
    }
  });

  testWidgets('a correction can be given up', (tester) async {
    final store = await open(
      tester,
      game: wonders(['Léa', 'Tom'], all.sublist(0, 1)),
    );
    await tap(tester, find.bySemanticsLabel(RegExp('^Military')));
    await type(tester, [1, 2]);
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();
    expect(saved(store).sheet, [all.first]);
    await tap(tester, find.bySemanticsLabel(RegExp('^Military')));
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
  });

  testWidgets('no category is passed by mistake', (tester) async {
    final store = await open(tester, game: wonders(['Léa', 'Tom']));
    // The rows are counted one after the other.
    await tester.tap(find.text('Guilds'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);

    await tap(tester, button('Enter the points'));
    VoidCallback? next() =>
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed;
    expect(next(), isNull, reason: 'nothing typed');
    await tester.enterText(field('Léa'), '-');
    await tester.pump();
    expect(next(), isNull, reason: 'still being typed');
    await tester.enterText(field('Léa'), '-2');
    await tester.pump();
    // Tapped twice: the second one finds the next category, empty.
    final at = tester.getCenter(button('Next: Treasury'));
    await tester.tapAt(at);
    await tester.pump();
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.text('2 of 7'), findsOneWidget);
    expect(saved(store).sheet, [
      [-2, 0],
    ]);

    // The keyboard's button goes on too.
    await type(tester, [1, 2]);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('3 of 7'), findsOneWidget);
  });

  testWidgets('a hero who joins late can be given their points', (
    tester,
  ) async {
    final store = await open(
      tester,
      game: wonders(['Léa', 'Tom'], all.sublist(0, 2)),
    );
    await tap(tester, find.byIcon(Icons.more_vert));
    await tap(tester, find.text('Add player'));
    await tester.enterText(find.byType(TextField), 'Ann');
    // Before the suggestions cover it.
    await tester.tap(button('Add player'));
    await tester.pumpAndSettle();
    expect(row(tester, 'Military'), 'Military, Léa 10, Tom -3, Ann 0');
    await tap(tester, find.bySemanticsLabel(RegExp('^Military')));
    await tester.enterText(field('Ann'), '4');
    await tester.pump();
    await tap(tester, button('Save'));
    expect(row(tester, 'Total'), 'Total, Léa 12, Tom 2, Ann 4');
    expect(saved(store).players.last.score, 4);
  });

  const party = [
    'Grand-mère Josette',
    'Tom',
    'Arya',
    'Saori',
    'Hugo',
    'Jeanne',
    'Milo',
    'Zoé',
    'Ann',
    'Ivy',
  ];
  for (final size in const [Size(320, 568), Size(360, 740), Size(844, 390)]) {
    for (final scale in [1.0, 2.0]) {
      for (final heroes in [2, 4, 7, 10]) {
        testWidgets('$heroes heroes fit $size, text at $scale', (tester) async {
          final points = List.generate(heroes, (i) => 10 * i - 12);
          await open(
            tester,
            game: wonders(party.sublist(0, heroes), List.filled(6, points)),
            locale: const Locale('fr'),
            size: size,
            textScale: scale,
          );
          await expectAccessible(tester, 'sheet');
          await tap(tester, button('Continuer\u00A0: Guildes'));
          await tester.enterText(field(party[heroes - 1]), '3');
          await tester.pumpAndSettle();
          // A field cut by the edge of a small screen is too small to tap.
          if (heroes == 2 && size.height > 700) {
            await expectAccessible(tester, 'entry');
          }
          await tap(tester, button('Voir la feuille'));
          await expectAccessible(tester, 'full sheet');
          await tap(tester, button('Terminer la quête'));
          expect(find.textContaining('triomphe'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final width in [320.0, 360.0]) {
    testWidgets('7 heroes are all seen at once, $width wide', (tester) async {
      await open(
        tester,
        game: wonders(party.sublist(0, 7), [List.filled(7, 10)]),
        size: Size(width, 740),
      );
      final sideways = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      );
      expect(
        tester.state<ScrollableState>(sideways).position.maxScrollExtent,
        0,
      );
    });
  }
}
