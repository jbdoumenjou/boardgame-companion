import 'dart:convert';

import 'package:boardgame_companion/features/score/games.dart';
import 'package:boardgame_companion/features/score/past_quests.dart';
import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:boardgame_companion/features/score/score_page.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final heroField = find.widgetWithText(TextField, 'Player name');

/// The handles of the party's cards, not the one drawn in the hint.
final handles = find.descendant(
  of: find.byType(PopupMenuButton<int>),
  matching: find.byIcon(Icons.drag_handle),
);

Future<void> addHero(WidgetTester tester, String name) async {
  await tester.enterText(heroField, name);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

/// Opens the settings of the game, unless they are.
Future<void> settings(WidgetTester tester) async {
  final edit = find.text('Edit');
  if (edit.evaluate().isEmpty) return;
  await tester.ensureVisible(edit);
  await tester.pumpAndSettle();
  await tester.tap(edit);
  await tester.pumpAndSettle();
}

/// Forgets the past hero [name].
Future<void> forget(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('Forget a hero'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pumpAndSettle();
}

/// The score page over [store], with a phone-sized screen.
Future<void> open(WidgetTester tester, Store store, {Locale? locale}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    localized(
      const ScorePage(),
      store: store,
      locale: locale ?? const Locale('en'),
    ),
  );
}

/// Starts a quest with [names] from the party screen.
Future<void> begin(WidgetTester tester, List<String> names) async {
  for (final name in names) {
    await addHero(tester, name);
  }
  await tester.ensureVisible(find.text('Begin the quest'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Begin the quest'));
  await tester.pumpAndSettle();
}

/// The saved game.
ScoreGame saved(Store store) =>
    ScoreGame.fromJson(store.read(ScorePage.gameKey)!);

/// Names top to bottom, as shown.
List<String> shownOrder(WidgetTester tester, List<String> names) {
  final found = [for (final n in names) (n, tester.getTopLeft(find.text(n)).dy)]
    ..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final f in found) f.$1];
}

void main() {
  testWidgets('gathers a party, without blanks or twins', (tester) async {
    await open(tester, MemoryStore());
    expect(find.text('Summon the party'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await addHero(tester, '  Léa ');
    await addHero(tester, 'léa');
    await addHero(tester, '   ');
    await tester.enterText(heroField, 'Hugo');
    await tester.tap(find.byTooltip('Add player'));
    await tester.pump();
    expect(find.text('Léa'), findsOneWidget);
    expect(find.text('Hugo'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Hugo'));
    await tester.pump();
    expect(find.text('Hugo'), findsNothing);
  });

  testWidgets('names are typed one after the other, the last joins as is', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    final waits = find.widgetWithText(FilledButton, 'Add a player');
    expect(tester.widget<FilledButton>(waits).onPressed, isNull);
    await tester.enterText(heroField, '  ');
    await tester.pump();
    expect(waits, findsOneWidget);

    // The keyboard stays from one name to the next.
    await addHero(tester, 'Léa');
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText('Tom');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byTooltip('Remove Tom'), findsOneWidget);

    // Done with no name closes it.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);

    // A name typed but not added is not lost.
    await tester.enterText(heroField, 'Arya');
    await tester.pump();
    await tester.tap(find.text('Begin the quest'));
    await tester.pumpAndSettle();
    expect(
      [for (final p in saved(store).players) p.name],
      ['Léa', 'Tom', 'Arya'],
    );
  });

  testWidgets('a single name is enough to begin', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await tester.enterText(heroField, 'Léa');
    await tester.pump();
    await tester.tap(find.text('Begin the quest'));
    await tester.pumpAndSettle();
    expect(saved(store).players.single.name, 'Léa');
  });

  for (final (size, scale, keyboard) in const [
    (Size(360, 640), 1.0, 0.0),
    (Size(360, 640), 1.0, 290.0),
    (Size(360, 640), 2.0, 0.0),
    (Size(780, 360), 1.0, 0.0),
  ]) {
    testWidgets('beginning needs no scrolling: ${size.width}×${size.height}, '
        'text at $scale, keyboard of $keyboard', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, MemoryStore());
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      for (final name in ['Léa', 'Tom', 'Arya', 'Saori']) {
        await addHero(tester, name);
      }
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      final button = tester.getRect(
        find.widgetWithText(FilledButton, 'Begin the quest'),
      );
      expect(button.bottom, lessThanOrEqualTo(size.height - keyboard));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Begin the quest'));
      await tester.pumpAndSettle();
      expect(find.text('Round 1'), findsOneWidget);
    });
  }

  for (final (size, scale, keyboard, again) in const [
    (Size(360, 640), 1.0, 290.0, false),
    (Size(360, 640), 1.0, 290.0, true),
    (Size(360, 640), 2.0, 290.0, false),
    (Size(360, 640), 2.0, 290.0, true),
    (Size(780, 360), 1.0, 200.0, false),
    (Size(780, 360), 1.0, 200.0, true),
  ]) {
    testWidgets('names suggested cover nothing in use: '
        '${size.width}×${size.height}, text at $scale'
        '${again ? ', with a game to play again' : ''}', (tester) async {
      final heroes = Heroes();
      for (final (i, name) in ['Groot', 'Greg', 'Grandpa', 'Gros'].indexed) {
        heroes.remember(name, i);
      }
      final parties = LastParties();
      if (again) {
        parties.remember(
          ScoreGame(
            players: [Player(name: 'Greg', cat: 1)],
            known: KnownGame.skyjo,
          ),
        );
      }
      final store = MemoryStore({
        ScorePage.heroesKey: heroes.toJson(),
        ScorePage.partiesKey: parties.toJson(),
      });
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, store);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      await tester.showKeyboard(heroField);
      await tester.enterText(heroField, 'gr');
      await tester.pumpAndSettle();

      // Between the field and the button, or the keyboard.
      final names = find.byType(ListView);
      final button = find.widgetWithText(FilledButton, 'Begin the quest');
      final pinned = button.evaluate().isNotEmpty;
      final list = tester.getRect(names);
      expect(list.top, greaterThanOrEqualTo(tester.getRect(heroField).bottom));
      expect(
        list.bottom,
        lessThanOrEqualTo(
          pinned ? tester.getRect(button).top : size.height - keyboard,
        ),
      );

      // The last one is reached by scrolling.
      final last = find.textContaining('New hero: gr', findRichText: true);
      await tester.dragUntilVisible(last, names, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(last.hitTestable(), findsOneWidget);
      if (!pinned) return;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Round 1'), findsOneWidget);
      expect(saved(store).players.single.name, 'gr');
    });
  }

  testWidgets('a phone on its side keeps room to type a name', (tester) async {
    await open(tester, MemoryStore());
    tester.view.physicalSize = const Size(780, 360);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    await tester.showKeyboard(heroField);
    await tester.pumpAndSettle();
    expect(tester.getRect(heroField).bottom, lessThanOrEqualTo(160));
    // The button comes after the settings.
    await addHero(tester, 'Léa');
    await tester.scrollUntilVisible(
      find.text('Begin the quest'),
      50,
      scrollable: find.byType(Scrollable).first,
    );
    await begin(tester, []);
    expect(find.text('Round 1'), findsOneWidget);
  });

  testWidgets('heroes move up and down without dragging', (tester) async {
    await open(tester, MemoryStore());
    final names = ['Arya', 'Léa', 'Tom'];
    for (final name in names) {
      await addHero(tester, name);
    }
    await tester.pumpAndSettle();
    Future<void> menu(String name) async {
      // The name a screen reader says, on the very button it taps.
      final handle = find.semantics.byLabel('Move $name');
      expect(handle, isSemantics(isButton: true, hasTapAction: true));
      tester.semantics.tap(handle);
      await tester.pumpAndSettle();
    }

    bool enabled(String step) => tester
        .widget<PopupMenuItem<int>>(
          find.widgetWithText(PopupMenuItem<int>, step),
        )
        .enabled;

    await menu('Tom');
    expect(enabled('Move down'), isFalse, reason: 'already last');
    await expectAccessible(tester, 'move menu');
    await tester.tap(find.text('Move up'));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Arya', 'Tom', 'Léa']);

    await menu('Arya');
    expect(enabled('Move up'), isFalse, reason: 'already first');
    await tester.tap(find.text('Move down'));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Tom', 'Arya', 'Léa']);
  });

  testWidgets('the move menu fits large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, MemoryStore());
    final names = ['Tom', 'Jan'];
    for (final name in names) {
      await addHero(tester, name);
    }
    await tester.pumpAndSettle();
    final handle = handles.first;
    await tester.scrollUntilVisible(
      find.text('Jan'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Move down'));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Jan', 'Tom']);
  });

  testWidgets('a handle held for a moment still drags', (tester) async {
    await open(tester, MemoryStore());
    final names = ['Arya', 'Léa', 'Tom'];
    for (final name in names) {
      await addHero(tester, name);
    }
    await tester.pumpAndSettle();
    final up = tester.getCenter(handles.first) - tester.getCenter(handles.last);
    final finger = await tester.startGesture(tester.getCenter(handles.last));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(up / 10);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Tom', 'Arya', 'Léa']);
    expect(find.text('Move up'), findsNothing);
  });

  testWidgets('a card held by its name drags, a plain drag does not', (
    tester,
  ) async {
    await open(tester, MemoryStore());
    final names = ['Arya', 'Léa', 'Tom'];
    for (final name in names) {
      await addHero(tester, name);
    }
    await tester.pumpAndSettle();
    final up =
        tester.getCenter(find.text('Arya')) -
        tester.getCenter(find.text('Tom'));
    await tester.timedDrag(find.text('Tom'), up, const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), names, reason: 'that scrolls');

    final finger = await tester.startGesture(
      tester.getCenter(find.text('Tom')),
    );
    await tester.pump(kLongPressTimeout + kPressTimeout);
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(up / 10);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Tom', 'Arya', 'Léa']);
  });

  testWidgets('the order is explained from two heroes on', (tester) async {
    await open(tester, MemoryStore());
    final hint = find.textContaining('Table order: drag');
    await addHero(tester, 'Arya');
    expect(hint, findsNothing);
    expect(handles, findsNothing, reason: 'nowhere to move');

    await addHero(tester, 'Tom');
    expect(hint, findsOneWidget);
    expect(handles, findsNWidgets(2));
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Table order: drag\s+the handle\s+to change it$'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('heroes are dragged into table order', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    final names = ['Arya', 'Léa', 'Tom'];
    for (final name in names) {
      await addHero(tester, name);
    }
    await tester.pumpAndSettle();
    final up = tester.getCenter(handles.first) - tester.getCenter(handles.last);
    await tester.timedDrag(handles.last, up, const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Tom', 'Arya', 'Léa']);

    // The Hall and the score sheet follow the table.
    await begin(tester, []);
    expect(shownOrder(tester, names), ['Tom', 'Arya', 'Léa']);
    await tester.tap(find.byTooltip('Score sheet'));
    await tester.pumpAndSettle();
    final columns = tester.widget<DataTable>(find.byType(DataTable)).columns;
    expect(
      [
        for (final column in columns.skip(1))
          ((column.label as Column).children.last as Text).data,
      ],
      ['Tom', 'Arya', 'Léa'],
    );

    // So does the saved quest, and its rematch.
    for (final game in [saved(store), saved(store).rematch()]) {
      expect([for (final p in game.players) p.name], ['Tom', 'Arya', 'Léa']);
    }
  });

  testWidgets('a screen reader can move a hero, in French too', (tester) async {
    await open(tester, MemoryStore(), locale: const Locale('fr'));
    for (final name in ['Arya', 'Tom']) {
      await tester.enterText(find.byType(TextField).first, name);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    tester.semantics.customAction(
      find.semantics.byLabel('Tom'),
      const CustomSemanticsAction(label: 'Déplacer vers le haut'),
    );
    await tester.pumpAndSettle();
    expect(shownOrder(tester, ['Arya', 'Tom']), ['Tom', 'Arya']);
  });

  testWidgets('a quest: score, undo, rank, end, rematch', (tester) async {
    final semantics = tester.ensureSemantics();
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa', 'Hugo']);
    expect(find.text('Hall of Legends'), findsOneWidget);
    expect(saved(store).players.map((p) => p.name), ['Léa', 'Hugo']);
    // The heroes are remembered for next time.
    expect(Heroes.fromJson(store.read(ScorePage.heroesKey)!).names, [
      'Hugo',
      'Léa',
    ]);

    await tester.tap(find.byTooltip('One point more for Hugo'));
    await tester.tap(find.byTooltip('One point more for Hugo'));
    await tester.tap(find.byTooltip('One point less for Léa'));
    await tester.pump();
    expect(find.text('-1 for Léa'), findsOneWidget);
    expect(saved(store).players.map((p) => p.score), [-1, 2]);
    expect(
      find.bySemanticsLabel('Hugo, 2 points, rank 1, leading, +2 this round'),
      findsOneWidget,
    );

    // Rows keep their place for the whole round: see the next test.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, ['Léa', 'Hugo']), ['Léa', 'Hugo']);

    // Undo from the bar, then from the app bar.
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(saved(store).players.map((p) => p.score), [0, 2]);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(saved(store).players.map((p) => p.score), [0, 1]);

    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    expect(saved(store).finished, isTrue);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('Resume the quest'));
    await tester.pumpAndSettle();
    expect(find.text('Hall of Legends'), findsOneWidget);
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rematch'));
    await tester.pumpAndSettle();
    expect(saved(store).players.map((p) => p.score), [0, 0]);
    expect(find.text('Hall of Legends'), findsOneWidget);
    // Nothing to undo in a fresh game.
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.undo))
          .onPressed,
      isNull,
    );
    semantics.dispose();
  });

  testWidgets('the score pad adds, subtracts, or takes a quick amount', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa']);

    Future<void> pad() async {
      await tester.tap(find.byTooltip('Change the score of Léa'));
      await tester.pumpAndSettle();
    }

    await pad();
    await tester.tap(find.text('+20'));
    await tester.pumpAndSettle();
    expect(saved(store).players.single.score, 20);

    await pad();
    await tester.enterText(find.byType(TextField), '7');
    await tester.tap(find.text('Subtract'));
    await tester.pumpAndSettle();
    expect(saved(store).players.single.score, 13);

    await pad();
    await tester.enterText(find.byType(TextField), '4');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(saved(store).players.single.score, 17);

    // Nothing typed, or zero: no change.
    await pad();
    await tester.tap(find.text('Add'));
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(saved(store).history.length, 3);
  });

  testWidgets('heroes of past quests come back with their cat', (tester) async {
    final store = MemoryStore({
      ScorePage.heroesKey: (Heroes()..remember('Mamie', 7)).toJson(),
    });
    await open(tester, store);
    expect(find.text('Heroes of past quests'), findsOneWidget);
    await tester.tap(find.text('Mamie'));
    await tester.pump();
    expect(find.text('Heroes of past quests'), findsNothing);

    await settings(tester);
    await tester.tap(find.text('Lowest wins'));
    await tester.pump();
    await tester.ensureVisible(find.text('Begin the quest'));
    await tester.pump();
    await tester.tap(find.text('Begin the quest'));
    await tester.pumpAndSettle();
    expect(saved(store).players.single.cat, 7);
    expect(saved(store).goal, Goal.lowest);
  });

  testWidgets('a hero can join mid-quest', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa']);

    Future<void> join(String? name) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add player'));
      await tester.pumpAndSettle();
      if (name == null) {
        await tester.tap(find.text('Cancel'));
      } else {
        await tester.enterText(find.byType(TextField), name);
        await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
      }
      await tester.pumpAndSettle();
    }

    await join(null);
    await join('LÉA');
    await join('Tom');
    expect(saved(store).players.map((p) => p.name), ['Léa', 'Tom']);
    expect(saved(store).players.map((p) => p.cat).toSet().length, 2);
    expect(find.text('Tom'), findsOneWidget);
    // Submitting from the keyboard works too.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add player'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Zoé');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(saved(store).players.length, 3);
  });

  testWidgets('leaving a quest asks first', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa']);

    Future<void> leave(String answer) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New party'));
      await tester.pumpAndSettle();
      expect(find.text('Leave this quest? Its scores will be lost.'), findsOne);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(answer),
        ),
      );
      await tester.pumpAndSettle();
    }

    await leave('Cancel');
    expect(find.text('Hall of Legends'), findsOneWidget);
    await leave('New party');
    expect(find.text('Summon the party'), findsOneWidget);
    expect(store.read(ScorePage.gameKey), isNull);
  });

  testWidgets('a quest in progress comes back after the app closes', (
    tester,
  ) async {
    final game =
        ScoreGame(
            players: [
              Player(name: 'Léa', cat: 0),
              Player(name: 'Hugo', cat: 1),
            ],
          )
          ..add(1, 4)
          ..endRound()
          ..add(0, 9);
    await open(tester, MemoryStore({ScorePage.gameKey: game.toJson()}));
    expect(find.text('Hall of Legends'), findsOneWidget);
    // In the order the last round left, Léa's 9 this round not counted.
    expect(shownOrder(tester, ['Léa', 'Hugo']), ['Hugo', 'Léa']);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('an unreadable save starts a new party', (tester) async {
    await open(tester, MemoryStore({ScorePage.gameKey: '{broken'}));
    expect(find.text('Summon the party'), findsOneWidget);
  });

  testWidgets('a storage that cannot write does not stop the game', (
    tester,
  ) async {
    await open(tester, FullStore());
    await begin(tester, ['Léa']);
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.pump();
    // The rank and the score.
    expect(find.text('1'), findsNWidgets(2));
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New party'));
    await tester.pumpAndSettle();
    // Nothing keeps the quest: the players choose to go on without it.
    await tester.tap(find.text('Leave anyway'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Summon the party'), findsOneWidget);
  });

  testWidgets('everyone level: everyone triumphs, in French too', (
    tester,
  ) async {
    final game = ScoreGame(
      players: [
        Player(name: 'Léa', cat: 0),
        Player(name: 'Hugo', cat: 1),
      ],
    )..finished = true;
    await open(
      tester,
      MemoryStore({ScorePage.gameKey: game.toJson()}),
      locale: const Locale('fr'),
    );
    expect(find.text('Léa et Hugo triomphent\u00A0!'), findsOneWidget);
    // Everyone first.
    expect(find.text('1. Léa'), findsOneWidget);
    expect(find.text('1. Hugo'), findsOneWidget);
    expect(find.text('Revanche'), findsOneWidget);
    expect(find.text('Nouvelle partie'), findsOneWidget);
  });

  testWidgets('rows keep the table order in a round, and move as it ends', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa', 'Hugo', 'Zoé']);
    const names = ['Léa', 'Hugo', 'Zoé'];
    // Going round the table: nobody moves, however long it takes.
    await tester.tap(find.byTooltip('One point more for Zoé'));
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byTooltip('One point more for Hugo'));
    await tester.tap(find.byTooltip('One point more for Zoé'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), names);

    await tester.tap(find.text('Next round'));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Zoé', 'Hugo', 'Léa']);

    // The next round keeps that order until it ends too.
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), ['Zoé', 'Hugo', 'Léa']);

    // Undone back into the first round: its order comes back.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('Undo'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(saved(store).round, 1);
    expect(shownOrder(tester, names), names);
  });

  testWidgets('±1, ±5 and ±10 on each hero; a hold repeats as one change', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa']);
    // Every amount, both ways, on each hero.
    for (final face in ['−10', '−5', '−1', '+1', '+5', '+10']) {
      expect(find.text(face), findsOneWidget);
    }
    expect(find.text('−5'), findsOneWidget);

    await tester.tap(find.byTooltip('5 points more for Léa'));
    await tester.pump();
    expect(saved(store).players.single.score, 5);

    // Held: one step at once, then faster and faster.
    final hold = await tester.startGesture(
      tester.getCenter(find.byTooltip('5 points more for Léa')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await tester.pump();
    final held = saved(store);
    expect(held.players.single.score, greaterThan(50));
    // The whole hold is one change, after the first tap.
    expect(held.history, hasLength(2));
    expect(find.text('+${held.history.last.amount} for Léa'), findsOneWidget);

    // Stays put once released.
    await tester.pump(const Duration(seconds: 1));
    expect(saved(store).players.single.score, held.players.single.score);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(saved(store).players.single.score, 5);
    await tester.tap(find.byTooltip('5 points less for Léa'));
    await tester.pump();
    expect(saved(store).players.single.score, 0);
  });

  testWidgets('reaching the goal ends the quest, which can be undone', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await addHero(tester, 'Léa');
    await addHero(tester, 'Hugo');
    await settings(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Game ends at (optional)'),
      '3',
    );
    await tester.pump();
    // As soon as it is reached, not with its round.
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await begin(tester, []);
    expect(saved(store).target, 3);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    // The hint shows until the first change.
    expect(find.text('Tap a score to add any amount'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('One point more for Hugo'));
      await tester.pump();
    }
    expect(find.text('Tap a score to add any amount'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    expect(saved(store).finished, isTrue);
    expect(find.byType(SnackBar), findsNothing);

    // A mistaken tap: undo it and play on.
    await tester.tap(find.text('Undo the last change'));
    await tester.pumpAndSettle();
    expect(find.text('Hall of Legends'), findsOneWidget);
    expect(saved(store).players[1].score, 2);
    expect(saved(store).finished, isFalse);
  });

  testWidgets('without a goal, no bar and no end', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Game ends at (optional)'),
      '0',
    );
    await begin(tester, ['Léa']);
    expect(saved(store).target, isNull);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('lowest wins: the limit ends the quest, the lowest triumphs', (
    tester,
  ) async {
    final game = ScoreGame(
      players: [
        Player(name: 'Léa', cat: 0),
        Player(name: 'Hugo', cat: 1),
      ],
      goal: Goal.lowest,
      target: 100,
    )..add(1, 99);
    final store = MemoryStore({ScorePage.gameKey: game.toJson()});
    await open(tester, store);
    await tester.tap(find.byTooltip('One point more for Hugo'));
    await tester.pumpAndSettle();
    expect(find.text('Léa triumphs!'), findsOneWidget);
  });

  /// Chooses [to] in the list of games, showing [from].
  Future<void> choose(WidgetTester tester, String from, String to) async {
    await tester.ensureVisible(find.text(from));
    await tester.tap(find.text(from));
    await tester.pumpAndSettle();
    await tester.tap(find.text(to).last);
    await tester.pumpAndSettle();
  }

  testWidgets('Skyjo: at 100 the round is played to its end', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await addHero(tester, 'Léa');
    await addHero(tester, 'Hugo');
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, []);
    expect(find.text('Skyjo'), findsOneWidget);
    expect(saved(store).goal, Goal.lowest);
    expect(saved(store).target, 100);

    // Léa passes 100 with the buttons, but Hugo's points are still to come.
    await tester.tap(find.byTooltip('Change the score of Léa'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '101');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(saved(store).finished, isFalse);
    expect(find.text('Last round!'), findsOneWidget);

    await tester.tap(find.byTooltip('10 points more for Hugo'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'End the quest'));
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    expect(saved(store).finished, isTrue);
    // No round is left to resume.
    expect(find.text('Resume the quest'), findsNothing);

    // Undo reopens the round, with its points.
    await tester.tap(find.text('Undo the last change'));
    await tester.pumpAndSettle();
    expect(find.text('Last round!'), findsOneWidget);
    expect([for (final p in saved(store).players) p.score], [101, 10]);
    await tester.tap(find.widgetWithText(FilledButton, 'End the quest'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rematch'));
    await tester.pumpAndSettle();
    expect(find.text('Skyjo'), findsOneWidget);
    expect(find.text('Round 1'), findsOneWidget);
  });

  testWidgets('a whole round is typed in one sheet, and undone at once', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Léa', 'Hugo', 'Tom']);
    List<int> scores() => [for (final p in saved(store).players) p.score];
    Finder field(String name) => find.widgetWithText(TextField, name);
    final end = find.widgetWithText(FilledButton, 'End the round');
    Future<void> openSheet() async {
      await tester.tap(find.text('Enter the points'));
      await tester.pumpAndSettle();
    }

    await openSheet();
    // In table order, and nothing to file yet.
    expect(
      [
        for (final f in tester.widgetList<TextField>(find.byType(TextField)))
          f.decoration!.labelText,
      ],
      ['Léa', 'Hugo', 'Tom'],
    );
    expect(tester.widget<FilledButton>(end).onPressed, isNull);
    await tester.showKeyboard(field('Tom'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(end, findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await openSheet();

    // The first hero is ready to type, then the keyboard goes from hero to
    // hero. Points can be negative, and nothing but a number.
    tester.testTextInput.enterText('12');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    tester.testTextInput.enterText('-2x');
    await tester.pump();

    // Closed by mistake, the sheet keeps what was typed.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(end, findsNothing);
    expect(scores(), [0, 0, 0]);
    await openSheet();
    expect(field('12'), findsOneWidget);
    expect(field('-2'), findsOneWidget);

    // Done on the last hero ends the round; left empty, they score 0.
    await tester.showKeyboard(field('Tom'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Round 2'), findsOneWidget);
    expect(scores(), [12, -2, 0]);

    // The next round starts empty.
    await openSheet();
    expect(field('12'), findsNothing);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // One undo takes the round back, ready to be corrected.
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Round 1'), findsOneWidget);
    expect(scores(), [0, 0, 0]);
    await openSheet();
    await tester.enterText(field('12'), '21');
    await tester.pump();
    await tester.tap(end);
    await tester.pumpAndSettle();
    expect(scores(), [21, -2, 0]);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a round waits for a negative score to be finished', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Tom', 'Ann']);
    await tester.tap(find.text('Enter the points'));
    await tester.pumpAndSettle();
    final ann = find.widgetWithText(TextField, 'Ann');
    await tester.enterText(find.widgetWithText(TextField, 'Tom'), '100');
    await tester.enterText(ann, '-');
    await tester.pump();
    final end = find.widgetWithText(FilledButton, 'End the round');
    expect(tester.widget<FilledButton>(end).onPressed, isNull);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(saved(store).finished, isFalse);

    await tester.enterText(ann, '-2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Ann triumphs!'), findsOneWidget);
    expect([for (final p in saved(store).players) p.score], [100, -2]);
  });

  testWidgets('points given with the buttons need no sheet', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Léa', 'Hugo']);
    final enter = find.text('Enter the points');
    final next = find.text('Next round');
    await tester.tap(enter);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hugo'), '30');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // The buttons take over from what was typed: the Hall shows it all.
    await tester.tap(find.byTooltip('5 points more for Léa'));
    await tester.pumpAndSettle();
    expect(enter, findsNothing);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Round 2'), findsOneWidget);
    expect([for (final p in saved(store).players) p.score], [5, 0]);

    // Undone, that round goes on with the buttons.
    expect(next, findsNothing);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(next, findsOneWidget);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '30'), findsNothing);
    expect(find.widgetWithText(TextField, '5'), findsNothing);
  });

  testWidgets('points taken back with the buttons leave the round to type', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Léa', 'Hugo']);
    final enter = find.text('Enter the points');
    List<int> scores() => [for (final p in saved(store).players) p.score];
    Future<void> tapTip(String tip) async {
      await tester.tap(find.byTooltip(tip));
      await tester.pumpAndSettle();
    }

    // With the opposite button, or the ✕ of the round's points.
    await tapTip('5 points more for Léa');
    expect(enter, findsNothing);
    await tapTip('5 points less for Léa');
    expect(enter, findsOneWidget);
    await tapTip('One point more for Hugo');
    await tapTip('Clear the points of Hugo this round');
    expect(enter, findsOneWidget);

    // Taking them back can be undone too.
    await tapTip('Undo');
    expect(scores(), [0, 1]);
    expect(enter, findsNothing);
    await tapTip('Undo');

    await tester.tap(enter);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hugo'), '30');
    await tester.pump();
    await tester.tap(find.text('End the round'));
    await tester.pumpAndSettle();
    expect(find.text('Round 2'), findsOneWidget);
    expect(scores(), [0, 30]);

    // Undone, the round is ready to be corrected.
    await tapTip('Undo');
    expect(scores(), [0, 0]);
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '30'), findsOneWidget);
  });

  testWidgets('undoing past a typed round leaves its points behind', (
    tester,
  ) async {
    final game =
        ScoreGame(
            players: [
              Player(name: 'Léa', cat: 0),
              Player(name: 'Hugo', cat: 1),
            ],
            known: KnownGame.skyjo,
          )
          ..add(0, 5)
          ..endRound()
          ..fileRound([30, 40]);
    await open(tester, MemoryStore({ScorePage.gameKey: game.toJson()}));
    // The typed round, the end of the first one, then its only change.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Enter the points'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '30'), findsNothing);
  });

  testWidgets('typed points that reach 100 end the quest', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Léa', 'Hugo']);
    await tester.tap(find.text('Enter the points'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Léa'), '100');
    await tester.pump();
    await tester.tap(find.text('End the round'));
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    await tester.tap(find.text('Undo the last change'));
    await tester.pumpAndSettle();
    expect(find.text('Round 1'), findsOneWidget);
    expect([for (final p in saved(store).players) p.score], [0, 0]);
  });

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Skyjo with Léa and Hugo, a round typed: 12 and 5.
  ScoreGame skyjo() => ScoreGame(
    players: [
      Player(name: 'Léa', cat: 0),
      Player(name: 'Hugo', cat: 1),
    ],
    goal: Goal.lowest,
    target: 100,
    known: KnownGame.skyjo,
  )..fileRound([12, 5]);

  /// Closes the app as it is, then opens the score page again.
  Future<void> restart(WidgetTester tester, Store store) async {
    await tester.pumpWidget(const SizedBox());
    await open(tester, store);
    await tester.pumpAndSettle();
  }

  /// Opens the round sheet, and reads what is in its fields.
  Future<List<String>> typed(WidgetTester tester) async {
    await tester.tap(find.text('Enter the points'));
    await tester.pumpAndSettle();
    return [
      for (final f in tester.widgetList<TextField>(find.byType(TextField)))
        f.controller!.text,
    ];
  }

  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
  }

  testWidgets('points being typed come back after the app closes', (
    tester,
  ) async {
    final store = MemoryStore({ScorePage.gameKey: skyjo().toJson()});
    await open(tester, store);
    expect(await typed(tester), ['', '']);
    await tester.enterText(find.widgetWithText(TextField, 'Léa'), '30');
    // A number still being typed.
    await tester.enterText(find.widgetWithText(TextField, 'Hugo'), '-');

    // The app closes with the sheet open.
    await restart(tester, store);
    expect(saved(store).players[0].score, 12);
    expect(await typed(tester), ['30', '-']);
    await tester.enterText(find.widgetWithText(TextField, 'Hugo'), '-2');
    await closeSheet(tester);

    // A hero who joins comes last, without points.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add player'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Tom');
    await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
    await tester.pumpAndSettle();
    await restart(tester, store);
    expect(await typed(tester), ['30', '-2', '']);

    // Filed, they are not asked for again.
    await tester.tap(find.text('End the round'));
    await tester.pumpAndSettle();
    await restart(tester, store);
    expect([for (final p in saved(store).players) p.score], [42, 3, 0]);
    expect(await typed(tester), ['', '', '']);
  });

  testWidgets('a round undone keeps its points after the app closes', (
    tester,
  ) async {
    final store = MemoryStore({ScorePage.gameKey: skyjo().toJson()});
    await open(tester, store);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    await restart(tester, store);
    expect(find.text('Round 1'), findsOneWidget);
    expect(saved(store).sheet, isEmpty);
    expect(await typed(tester), ['12', '5']);
  });

  testWidgets('points typed are dropped once given with the buttons', (
    tester,
  ) async {
    final store = MemoryStore({ScorePage.gameKey: skyjo().toJson()});
    await open(tester, store);
    await typed(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Léa'), '30');
    await closeSheet(tester);
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('One point less for Léa'));
    await tester.pumpAndSettle();
    await restart(tester, store);
    expect(await typed(tester), ['', '']);
  });

  testWidgets('points typed wait for a quest ended to be resumed', (
    tester,
  ) async {
    final store = MemoryStore({ScorePage.gameKey: skyjo().toJson()});
    await open(tester, store);
    await typed(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Léa'), '30');
    await closeSheet(tester);
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    // The app closed once the quest was in the records, not off the screen.
    final past = PastQuests([saved(store)]);
    await store.write(ScorePage.pastKey, past.toJson());
    await restart(tester, store);
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    expect(store.read(ScorePage.pastKey), '[]');
    await tapVisible(tester, find.text('Resume the quest'));
    expect(await typed(tester), ['30', '']);
    await closeSheet(tester);

    // A rematch starts without them.
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Rematch'));
    await restart(tester, store);
    expect(await typed(tester), ['', '']);
    expect(store.read(ScorePage.pastKey), isNot(contains('typed')));
  });

  for (final (what, points, shown) in [
    ('from an earlier version', null, ['', '']),
    ('for more heroes', ['30', '4', '-'], ['30', '4']),
    ('for fewer heroes', ['30'], ['30', '']),
    ('that are no texts', [30, 4], ['', '']),
    ('that are no list', 'thirty', ['', '']),
  ]) {
    testWidgets('a quest opens with points typed $what', (tester) async {
      final store = MemoryStore({
        ScorePage.gameKey: jsonEncode({...skyjo().toMap(), 'typed': ?points}),
      });
      await open(tester, store);
      expect(find.text('Round 2'), findsOneWidget);
      expect(await typed(tester), shown);
      await tester.enterText(find.widgetWithText(TextField, 'Hugo'), '8');
      await tester.pump();
      await tester.tap(find.text('End the round'));
      await tester.pumpAndSettle();
      expect(saved(store).players[1].score, 13);
    });
  }

  testWidgets('the round sheet fits a big party, large text and a keyboard', (
    tester,
  ) async {
    final game = ScoreGame(
      players: [for (var i = 0; i < 10; i++) Player(name: 'Hero $i', cat: i)],
      known: KnownGame.sixNimmt,
    );
    final store = MemoryStore({ScorePage.gameKey: game.toJson()});
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, store);
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter the points'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hero 0'), '7');
    await tester.pump();
    await tester.ensureVisible(find.text('End the round'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End the round'));
    await tester.pumpAndSettle();
    expect(saved(store).players.first.score, 7);
    expect(tester.takeException(), isNull);
  });

  testWidgets('6 qui prend\u00A0! has its French name, and its own limit', (
    tester,
  ) async {
    final game = ScoreGame(
      players: [Player(name: 'Léa', cat: 0)],
      known: KnownGame.sixNimmt,
    );
    final store = MemoryStore({ScorePage.gameKey: game.toJson()});
    await open(tester, store, locale: const Locale('fr'));
    expect(find.text('6 qui prend\u00A0!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await open(tester, MemoryStore());
    await choose(tester, 'Another game', '6 nimmt!');
    expect(find.text('Lowest wins · Ends at 66'), findsOneWidget);
  });

  final gameName = find.widgetWithText(TextField, 'Name of the game');
  final gameNameOptional = find.widgetWithText(
    TextField,
    'Name of the game (optional)',
  );
  final goalField = find.widgetWithText(TextField, 'Game ends at (optional)');
  final roundsField = find.widgetWithText(
    TextField,
    'Number of rounds (optional)',
  );

  /// Closes the app and its quest, then opens the score page again.
  Future<void> reopen(WidgetTester tester, Store store) async {
    await tester.pumpWidget(const SizedBox());
    await store.remove(ScorePage.gameKey);
    await open(tester, store);
  }

  testWidgets('the last party of each game comes back in one tap', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    final same = find.textContaining('Same party as last time');
    // No last party yet.
    expect(same, findsNothing);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Léa', 'Hugo', 'Tom']);
    // Ann joins on the way.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add player'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ann');
    await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
    await tester.pumpAndSettle();
    final cats = [for (final p in saved(store).players) p.cat];

    // The app closes, and that quest is over.
    await tester.pumpWidget(const SizedBox());
    await store.remove(ScorePage.gameKey);
    await open(tester, store);
    // Any game has no last party of its own.
    expect(same, findsNothing);
    await choose(tester, 'Another game', 'Skyjo');
    expect(
      find.text('Same party as last time\nLéa, Hugo, Tom, Ann'),
      findsOneWidget,
    );

    // Forgotten heroes stay away, until brought back.
    await forget(tester, 'Hugo');
    expect(find.text('Same party as last time\nLéa, Tom, Ann'), findsOneWidget);
    expect(store.read(ScorePage.partiesKey), isNot(contains('Hugo')));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    await tester.tap(same);
    await tester.pumpAndSettle();
    expect(same, findsNothing);
    await begin(tester, []);
    expect(
      [for (final p in saved(store).players) p.name],
      ['Léa', 'Hugo', 'Tom', 'Ann'],
    );
    expect([for (final p in saved(store).players) p.cat], cats);
  });

  testWidgets('a new hero with a forgotten name joins no old party', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Léa', 'Hugo']);
    await tester.pumpWidget(const SizedBox());
    await store.remove(ScorePage.gameKey);
    await open(tester, store);
    await forget(tester, 'Hugo');

    // Another Hugo plays any game, once the undo bar has left the button.
    expect(find.text('Hugo forgotten'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('Hugo forgotten'), findsNothing);
    await begin(tester, ['Hugo']);
    await tester.pumpWidget(const SizedBox());
    await store.remove(ScorePage.gameKey);
    await open(tester, store);
    expect(find.text('Same party as last time\nHugo'), findsOneWidget);
    await choose(tester, 'Another game', 'Skyjo');
    expect(find.text('Same party as last time\nLéa'), findsOneWidget);
  });

  testWidgets('the last game is played again in one tap', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    expect(find.textContaining('again'), findsNothing);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote');
    await tester.enterText(goalField, '1000');
    await begin(tester, ['Tom', 'Léa']);
    final cats = [for (final p in saved(store).players) p.cat];
    await reopen(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Hugo']);
    await reopen(tester, store);
    expect(find.text('Play Skyjo again'), findsOneWidget);
    await choose(tester, 'Another game', 'Belote');
    await begin(tester, ['Tom', 'Léa']);
    await reopen(tester, store);

    // Its settings change without a quest: the card plays with them.
    await choose(tester, 'Another game', 'Belote');
    await tapVisible(tester, find.text('Edit or delete'));
    await tester.enterText(goalField, '500');
    await tapVisible(tester, find.text('Save'));
    await choose(tester, 'Belote', 'Another game');

    final again = find.text('Play Belote again');
    expect(find.text('Or a new quest'), findsOneWidget);
    expect(find.text('Summon the party'), findsNothing);
    // It makes way once a new party gathers.
    await addHero(tester, 'Hugo');
    expect(again, findsNothing);
    expect(find.text('Summon the party'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Hugo'));
    await tester.pumpAndSettle();

    // Only its party plays, not a name still in the field.
    await tester.enterText(heroField, 'Ann');
    await tester.pumpAndSettle();
    await tapVisible(tester, again);
    final game = saved(store);
    expect((game.ownName, game.target), ('Belote', 500));
    expect([for (final p in game.players) p.name], ['Tom', 'Léa']);
    expect([for (final p in game.players) p.cat], cats);
  });

  testWidgets('a forgotten hero leaves the names suggested', (tester) async {
    final heroes = Heroes()
      ..remember('Mamie', 7)
      ..remember('Tom', 3);
    final store = MemoryStore({ScorePage.heroesKey: heroes.toJson()});
    await open(tester, store);
    final suggestion = find.widgetWithText(ListTile, 'Mamie');
    final asNew = find.textContaining('New hero: Mamie', findRichText: true);
    Future<void> leaveField() async {
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
    }

    await tester.enterText(heroField, 'Mamie');
    await tester.pumpAndSettle();
    expect(suggestion, findsOneWidget);
    await leaveField();

    // The text is the same, but it names nobody known any more.
    await forget(tester, 'Mamie');
    await tester.showKeyboard(heroField);
    await tester.pumpAndSettle();
    expect(suggestion, findsNothing);
    expect(asNew, findsOneWidget);
    await leaveField();

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    await tester.showKeyboard(heroField);
    await tester.pumpAndSettle();
    expect(suggestion, findsOneWidget);
    expect(asNew, findsNothing);
  });

  testWidgets('a forgotten game or party is not played again', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await choose(tester, 'Another game', 'Skyjo');
    await begin(tester, ['Hugo']);
    await reopen(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote');
    await begin(tester, ['Tom']);
    await reopen(tester, store);
    expect(find.text('Play Belote again'), findsOneWidget);

    await choose(tester, 'Another game', 'Belote');
    await tapVisible(tester, find.text('Edit or delete'));
    await tapVisible(tester, find.text('Delete this game'));
    expect(find.text('Play Skyjo again'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Play Belote again'), findsOneWidget);

    await forget(tester, 'Tom');
    expect(find.textContaining('again'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Play Belote again'), findsOneWidget);

    // A game without a name has only its party.
    await choose(tester, 'Belote', 'Another game');
    await begin(tester, ['Tom']);
    await reopen(tester, store);
    expect(find.textContaining('again'), findsNothing);
    expect(find.text('Same party as last time\nTom'), findsOneWidget);
  });

  testWidgets('the settings fold on one line', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    expect(goalField, findsNothing);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote');
    await tester.enterText(goalField, '1000');
    await tapVisible(tester, find.text('Fewer settings'));
    expect(goalField, findsNothing);
    expect(find.text('Belote · Highest wins · Ends at 1000'), findsOneWidget);
    await choose(tester, 'Another game', 'Skyjo');
    await settings(tester);
    await tester.enterText(goalField, '50');
    await tapVisible(tester, find.text('Fewer settings'));
    expect(find.text('Lowest wins · Ends at 50'), findsOneWidget);
    await begin(tester, ['Léa']);
    expect(saved(store).target, 50);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the card to play again fits a small phone, text at $scale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final names = ['Grand-mère Josette', 'Léa', 'Tom', 'Arya', 'Saori'];
      final parties = LastParties()
        ..remember(
          ScoreGame(
            players: [
              for (final (i, name) in names.indexed) Player(name: name, cat: i),
            ],
            known: KnownGame.sevenWonders,
          ),
        );
      final store = MemoryStore({ScorePage.partiesKey: parties.toJson()});
      await open(tester, store);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectAccessible(tester, 'play again');
      final card = find.semantics.byLabel(RegExp('Play 7 Wonders again'));
      expect(card, isSemantics(isButton: true, hasTapAction: true));
      tester.semantics.tap(card);
      await tester.pumpAndSettle();
      expect([for (final p in saved(store).players) p.name], names);
    });
  }

  testWidgets('unreadable last parties are left out', (tester) async {
    await open(tester, MemoryStore({ScorePage.partiesKey: '{broken'}));
    expect(find.textContaining('Same party'), findsNothing);
    await begin(tester, ['Léa']);
    expect(find.text('Hall of Legends'), findsOneWidget);
  });

  testWidgets('a chosen game can be changed, or left for any game', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    final target = find.widgetWithText(TextField, 'Game ends at (optional)');
    String shown() => tester.widget<TextField>(target).controller!.text;
    await choose(tester, 'Another game', 'Skyjo');
    // A known game shows its settings in one line.
    expect(find.text('Lowest wins · Ends at 100'), findsOneWidget);
    expect(target, findsNothing);
    await tester.tap(find.text('Edit'));
    await tester.pump();
    expect(shown(), '100');
    await choose(tester, 'Skyjo', 'Another game');
    expect(find.text('Highest wins · No limit'), findsOneWidget);
    await settings(tester);
    expect(shown(), isEmpty);
    expect(
      tester
          .widget<SegmentedButton<Goal>>(find.byType(SegmentedButton<Goal>))
          .selected,
      {Goal.highest},
    );
    await choose(tester, 'Another game', 'Skyjo');
    await tester.tap(find.text('Edit'));
    await tester.pump();
    await tester.enterText(target, '50');
    await begin(tester, ['Léa']);
    expect(saved(store).known, KnownGame.skyjo);
    expect(saved(store).target, 50);
  });

  List<OwnGame> ownGames(Store store) =>
      OwnGames.fromJson(store.read(ScorePage.gamesKey)!).all;

  /// The names in the list of games, which it leaves on [from].
  Future<List<String>> listed(WidgetTester tester, String from) async {
    await tapVisible(tester, find.text(from));
    final names = [
      for (final item in tester.widgetList<DropdownMenuItem<Object?>>(
        find.byType(DropdownMenuItem<Object?>),
      ))
        switch (item.child) {
          Semantics(child: Text(:final data!)) => '— $data —',
          Padding(child: Text(:final data!)) => data,
          Text(:final data!) => data,
          _ => '?',
        },
    ];
    await tester.tap(find.text(from).last);
    await tester.pumpAndSettle();
    return names;
  }

  testWidgets('a named game is in the list the next time, with its settings', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    expect(
      find.text('With a name, it will be in the list next time'),
      findsOneWidget,
    );
    await settings(tester);
    await tester.enterText(gameNameOptional, ' Belote ');
    await tester.tap(find.text('Lowest wins'));
    await settings(tester);
    await tester.enterText(goalField, '1000');
    await settings(tester);
    await tester.enterText(roundsField, '12');
    await begin(tester, ['Léa', 'Tom']);
    // The quest carries its name, and takes a whole round at once.
    expect(find.text('Belote'), findsOneWidget);
    expect(find.text('Enter the points'), findsOneWidget);

    await reopen(tester, store);
    // It belongs to Belote, not to any game.
    expect(find.textContaining('Same party'), findsNothing);
    await choose(tester, 'Another game', 'Belote');
    expect(find.text('Lowest wins · Ends at 1000 · 12 rounds'), findsOneWidget);
    expect(goalField, findsNothing);
    await tester.tap(find.text('Same party as last time\nLéa, Tom'));
    await tester.pumpAndSettle();
    await begin(tester, []);
    final game = saved(store);
    expect(
      (game.ownName, game.goal, game.target, game.rounds, game.fullRounds),
      ('Belote', Goal.lowest, 1000, 12, true),
    );
    expect(ownGames(store), hasLength(1));
  });

  bool fullRounds(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

  testWidgets('a goal typed lets everyone count the round before the end', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(goalField, '100');
    await begin(tester, ['Léa', 'Hugo']);
    Future<void> add(String name, String points) async {
      await tester.tap(find.byTooltip('Change the score of $name'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), points);
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
    }

    // Léa reaches it first, but Hugo made more in the same round.
    await add('Léa', '101');
    expect(saved(store).finished, isFalse);
    expect(find.text('Last round!'), findsOneWidget);
    await add('Hugo', '105');
    await tester.tap(find.widgetWithText(FilledButton, 'End the quest'));
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
  });

  testWidgets('rounds are played to their end when there is a goal', (
    tester,
  ) async {
    await open(tester, MemoryStore());
    await settings(tester);
    // A number of rounds alone needs nothing.
    await tester.enterText(roundsField, '12');
    await tester.pump();
    expect(fullRounds(tester), isFalse);
    for (final (goal, on) in [
      ('1000', true),
      ('', false),
      ('50', true),
      ('0', false),
    ]) {
      await tester.enterText(goalField, goal);
      await tester.pump();
      expect(fullRounds(tester), on, reason: 'goal "$goal"');
    }
  });

  testWidgets('the switch stays as the players left it', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);

    /// Erases the goal, then types another.
    Future<void> retype(String goal) async {
      await settings(tester);
      for (final text in ['', goal]) {
        await tester.enterText(goalField, text);
        await tester.pump();
      }
    }

    await tester.enterText(goalField, '1000');
    await tapVisible(tester, find.byType(Switch));
    await retype('500');
    expect(fullRounds(tester), isFalse);
    await reopen(tester, store);
    await retype('400');
    expect(fullRounds(tester), isFalse);

    // Turned on by hand, it needs no goal.
    await tapVisible(tester, find.byType(Switch));
    await retype('');
    await reopen(tester, store);
    await retype('300');
    await retype('');
    expect(fullRounds(tester), isTrue);
  });

  testWidgets('leaving changes nothing to what the switch follows', (
    tester,
  ) async {
    final store = MemoryStore();
    Future<void> type(String goal) async {
      await tester.enterText(goalField, goal);
      await tester.pump();
    }

    // Nobody touched the switch: it still follows the goal.
    await open(tester, store);
    await settings(tester);
    await type('100');
    await reopen(tester, store);
    await settings(tester);
    expect(fullRounds(tester), isTrue);
    await type('');
    expect(fullRounds(tester), isFalse);

    // Turned off by hand, it stays off, even left without a goal.
    await type('100');
    await tapVisible(tester, find.byType(Switch));
    await type('');
    await reopen(tester, store);
    await settings(tester);
    await type('50');
    expect(fullRounds(tester), isFalse);

    // Saved before the switch followed the goal: it stays as it was with a
    // goal, and follows the first one typed.
    for (final (goal, on) in [('50', false), ('', true)]) {
      await type(goal);
      final draft = jsonDecode(store.read(ScorePage.nextKey)!) as Map;
      draft.remove('fullRoundsChosen');
      await store.write(ScorePage.nextKey, jsonEncode(draft));
      await reopen(tester, store);
      await settings(tester);
      await type('60');
      expect(fullRounds(tester), on);
    }
  });

  testWidgets('a game keeps its own way to end', (tester) async {
    final games = OwnGames([
      const OwnGame(name: 'Catan', target: 10),
      const OwnGame(name: 'Tarot'),
      const OwnGame(name: 'Uno', fullRounds: true),
    ]);
    final store = MemoryStore({ScorePage.gamesKey: games.toJson()});
    await open(tester, store);
    // Its goal ends it at once: edited or played again, it still does.
    await choose(tester, 'Another game', 'Catan');
    await tapVisible(tester, find.text('Edit or delete'));
    for (final goal in ['', '12']) {
      await tester.enterText(goalField, goal);
      await tester.pump();
    }
    expect(fullRounds(tester), isFalse);
    await begin(tester, ['Léa', 'Hugo']);
    expect((saved(store).target, saved(store).fullRounds), (12, false));
    await reopen(tester, store);
    await tapVisible(tester, find.text('Play Catan again'));
    expect((saved(store).target, saved(store).fullRounds), (12, false));

    for (final (name, edit, on) in [
      // These play their rounds to the end, whatever their goal.
      ('Skyjo', 'Edit', true),
      ('Uno', 'Edit or delete', true),
      // This one has no goal, nor the switch on: it follows the goal.
      ('Tarot', 'Edit or delete', false),
    ]) {
      await store.remove(ScorePage.nextKey);
      await reopen(tester, store);
      await choose(tester, 'Another game', name);
      await tapVisible(tester, find.text(edit));
      for (final (goal, now) in [('50', true), ('', on)]) {
        await tester.enterText(goalField, goal);
        await tester.pump();
        expect(fullRounds(tester), now, reason: '$name, goal "$goal"');
      }
    }
  });

  testWidgets('without a name, nothing is kept', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, '  ');
    await settings(tester);
    await tester.enterText(goalField, '50');
    await begin(tester, ['Léa']);
    expect(find.text('Hall of Legends'), findsOneWidget);
    expect(store.read(ScorePage.gamesKey), isNull);
  });

  testWidgets('own games: the last played first, none twice', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    for (final name in ['Belote', 'Uno']) {
      await settings(tester);
      await tester.enterText(gameNameOptional, name);
      await begin(tester, ['Léa']);
      await reopen(tester, store);
    }
    expect(await listed(tester, 'Another game'), [
      'Another game',
      '— Your games —',
      'Uno',
      'Belote',
      '— Built-in games —',
      '6 nimmt!',
      '7 Wonders',
      'Skyjo',
    ]);
    // The same name says that it replaces the game, and keeps it as written.
    await settings(tester);
    await tester.enterText(gameNameOptional, 'belote');
    await tester.pump();
    expect(find.text('Replaces your game Belote'), findsOneWidget);
    await settings(tester);
    await tester.enterText(goalField, '500');
    await begin(tester, ['Léa']);
    expect(
      [for (final g in ownGames(store)) (g.name, g.target)],
      [('Belote', 500), ('Uno', null)],
    );
  });

  testWidgets('an own game is renamed and changed without a quest', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Blote');
    await settings(tester);
    await tester.enterText(goalField, '100');
    await begin(tester, ['Léa', 'Tom']);
    await reopen(tester, store);
    await choose(tester, 'Another game', 'Blote');
    await tapVisible(tester, find.text('Edit or delete'));
    await expectAccessible(tester, 'own game settings');
    await tester.enterText(gameName, 'Belote');
    await settings(tester);
    await tester.enterText(goalField, '1000');
    await tapVisible(tester, find.text('Save'));
    expect(find.text('Highest wins · Ends at 1000'), findsOneWidget);
    expect(await listed(tester, 'Belote'), isNot(contains('Blote')));

    // Its last party follows it, and it is still the game chosen.
    await reopen(tester, store);
    expect(find.text('Belote'), findsOneWidget);
    expect(find.text('Highest wins · Ends at 1000'), findsOneWidget);
    expect(find.text('Same party as last time\nLéa, Tom'), findsOneWidget);
  });

  testWidgets('the party being made comes back, until its quest begins', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    for (final name in ['Léa', 'Hugo', 'Tom', 'Ann']) {
      await addHero(tester, name);
    }
    await choose(tester, 'Another game', 'Skyjo');
    await tapVisible(tester, find.byTooltip('Remove Hugo'));
    await reopen(tester, store);
    expect(find.text('Hugo'), findsNothing);
    await tapVisible(tester, handles.last);
    await tester.tap(find.text('Move up'));
    await tester.pumpAndSettle();

    await reopen(tester, store);
    expect(shownOrder(tester, ['Léa', 'Tom', 'Ann']), ['Léa', 'Ann', 'Tom']);
    expect(find.text('Skyjo'), findsOneWidget);
    await begin(tester, []);
    final game = saved(store);
    expect([for (final p in game.players) p.name], ['Léa', 'Ann', 'Tom']);
    // Each with the cat they had: Hugo's is not given again.
    expect([for (final p in game.players) p.cat], [0, 3, 2]);
    expect(game.known, KnownGame.skyjo);

    // Léa is only suggested.
    await reopen(tester, store);
    expect(find.byTooltip('Remove Léa'), findsNothing);
    expect(find.text('Another game'), findsOneWidget);
  });

  testWidgets('the settings being typed come back', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote');
    await tapVisible(tester, find.text('Lowest wins'));
    await tester.enterText(goalField, '1000');
    await tester.enterText(roundsField, '12');

    await reopen(tester, store);
    expect(
      find.text('Belote · Lowest wins · Ends at 1000 · 12 rounds'),
      findsOneWidget,
    );
    // Each number is kept as it is typed, with nothing changed after it.
    for (final (field, text) in [
      (goalField, 'Belote · Lowest wins · Ends at 7 · 12 rounds'),
      (roundsField, 'Belote · Lowest wins · Ends at 7 · 7 rounds'),
    ]) {
      await settings(tester);
      await tester.enterText(field, '7');
      await reopen(tester, store);
      expect(find.text(text), findsOneWidget);
    }
    await begin(tester, ['Léa']);
    final game = saved(store);
    expect(
      (game.ownName, game.goal, game.target, game.rounds, game.fullRounds),
      ('Belote', Goal.lowest, 7, 7, true),
    );
  });

  testWidgets('a game typed again comes back under its own name', (
    tester,
  ) async {
    final store = MemoryStore({
      ScorePage.gamesKey: OwnGames([const OwnGame(name: 'Belote')]).toJson(),
    });
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'belote');
    await reopen(tester, store);
    await begin(tester, ['Léa']);
    expect(ownGames(store).single.name, 'Belote');
  });

  testWidgets('a name left half typed renames no game', (tester) async {
    final store = MemoryStore({
      ScorePage.gamesKey: OwnGames([const OwnGame(name: 'Belote')]).toJson(),
      ScorePage.partiesKey: '{"own:Belote":["Tom"]}',
    });
    await open(tester, store);
    await settings(tester);
    // On the way to Belote Junior.
    await tester.enterText(gameNameOptional, 'Belote');
    await reopen(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote Junior');
    await begin(tester, ['Léa']);
    expect(
      [for (final g in ownGames(store)) g.name],
      ['Belote Junior', 'Belote'],
    );
    expect(store.read(ScorePage.partiesKey), contains('"own:Belote":["Tom"]'));
  });

  testWidgets('a game deleted leaves any game the next time', (tester) async {
    final store = MemoryStore({
      ScorePage.gamesKey: OwnGames([const OwnGame(name: 'Belote')]).toJson(),
    });
    await open(tester, store);
    await addHero(tester, 'Léa');
    await choose(tester, 'Another game', 'Belote');
    await tapVisible(tester, find.text('Edit or delete'));
    await tapVisible(tester, find.text('Delete this game'));
    await reopen(tester, store);
    expect(find.text('Another game'), findsOneWidget);
    expect(find.textContaining('Belote'), findsNothing);
    expect(find.text('Léa'), findsOneWidget);
  });

  testWidgets('a game gone from the list is not made again', (tester) async {
    final store = MemoryStore({
      ScorePage.gamesKey: OwnGames([
        const OwnGame(name: 'Belote', goal: Goal.lowest, target: 1000),
      ]).toJson(),
    });
    await open(tester, store);
    await addHero(tester, 'Léa');
    await choose(tester, 'Another game', 'Belote');
    // The list was saved without it, but not the party being made.
    await store.write(ScorePage.gamesKey, OwnGames().toJson());
    await reopen(tester, store);
    expect(find.text('Another game'), findsOneWidget);
    await begin(tester, []);
    final game = saved(store);
    expect(game.players.single.name, 'Léa');
    expect((game.ownName, game.goal, game.target), (null, Goal.highest, null));
    expect(ownGames(store), isEmpty);
  });

  testWidgets('a game picked comes back under its name in the list', (
    tester,
  ) async {
    final store = MemoryStore({
      ScorePage.gamesKey: OwnGames([const OwnGame(name: 'Belote')]).toJson(),
    });
    await open(tester, store);
    await choose(tester, 'Another game', 'Belote');
    // The list was saved with its new name, but not the party being made.
    await store.write(
      ScorePage.gamesKey,
      OwnGames([const OwnGame(name: 'BELOTE')]).toJson(),
    );
    await reopen(tester, store);
    await begin(tester, ['Léa']);
    expect(ownGames(store).single.name, 'BELOTE');
    expect(saved(store).ownName, 'BELOTE');
  });

  testWidgets('a name left between two words keeps its space', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote ');
    await reopen(tester, store);
    await settings(tester);
    expect(
      tester.widget<TextField>(gameNameOptional).controller!.text,
      'Belote ',
    );
    await begin(tester, ['Léa']);
    expect(saved(store).ownName, 'Belote');
  });

  testWidgets('a party being made that cannot be read is left out', (
    tester,
  ) async {
    await open(tester, UnreadableStore(ScorePage.nextKey));
    expect(find.text('Another game'), findsOneWidget);
    await begin(tester, ['Léa']);
    expect(find.text('Hall of Legends'), findsOneWidget);
  });

  testWidgets('an unreadable party being made is left out', (tester) async {
    await open(tester, MemoryStore({ScorePage.nextKey: '{broken'}));
    expect(find.text('Another game'), findsOneWidget);
    await begin(tester, ['Léa']);
    expect(find.text('Hall of Legends'), findsOneWidget);
  });

  testWidgets('an own game is forgotten, and brought back', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Belote');
    await settings(tester);
    await tester.enterText(goalField, '1000');
    await begin(tester, ['Léa', 'Tom']);
    await reopen(tester, store);
    Future<void> delete() async {
      await tapVisible(tester, find.text('Edit or delete'));
      await tapVisible(tester, find.text('Delete this game'));
    }

    await choose(tester, 'Another game', 'Belote');
    await delete();
    expect(find.text('Belote deleted'), findsOneWidget);
    expect(ownGames(store), isEmpty);
    expect(store.read(ScorePage.partiesKey), isNot(contains('Belote')));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Highest wins · Ends at 1000'), findsOneWidget);
    expect(find.text('Same party as last time\nLéa, Tom'), findsOneWidget);
    expect(ownGames(store).single.target, 1000);

    await delete();
    await reopen(tester, store);
    expect(await listed(tester, 'Another game'), [
      'Another game',
      '6 nimmt!',
      '7 Wonders',
      'Skyjo',
    ]);
  });

  testWidgets('an own game is deleted while editing it, and brought back', (
    tester,
  ) async {
    final store = MemoryStore({
      ScorePage.gamesKey: OwnGames([
        const OwnGame(name: 'Uno'),
        const OwnGame(name: 'Belote', target: 1000, rounds: 12),
        const OwnGame(name: 'Golf', goal: Goal.lowest),
      ]).toJson(),
      ScorePage.partiesKey: '{"own:Belote":["Léa","Tom"]}',
    });
    await open(tester, store);
    final games = store.read(ScorePage.gamesKey);
    final parties = store.read(ScorePage.partiesKey);
    await choose(tester, 'Another game', 'Belote');
    await tapVisible(tester, find.text('Edit or delete'));
    // Typed, but not saved.
    await tester.enterText(gameName, 'Tarot');
    await settings(tester);
    await tester.enterText(goalField, '5');
    await tapVisible(tester, find.text('Delete this game'));
    expect([for (final g in ownGames(store)) g.name], ['Uno', 'Golf']);
    expect(store.read(ScorePage.partiesKey), '{}');

    // It comes back as it was saved, in its place and with its party.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.read(ScorePage.gamesKey), games);
    expect(store.read(ScorePage.partiesKey), parties);
    expect(
      find.text('Highest wins · Ends at 1000 · 12 rounds'),
      findsOneWidget,
    );
    expect(find.text('Same party as last time\nLéa, Tom'), findsOneWidget);
    await tapVisible(tester, find.text('Edit or delete'));
    expect(find.widgetWithText(TextField, 'Belote'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1000'), findsOneWidget);
    expect(find.text('Tarot'), findsNothing);
  });

  /// Keeps one game per name, last played first, each with its own hero.
  Future<void> playEach(
    WidgetTester tester,
    Store store,
    Map<String, String> heroes,
  ) async {
    await open(tester, store);
    for (final MapEntry(key: name, value: hero) in heroes.entries) {
      await settings(tester);
      await tester.enterText(gameNameOptional, name);
      await begin(tester, [hero]);
      await reopen(tester, store);
    }
  }

  /// Gives [game] the name [to] with the pencil, and saves it.
  Future<void> rename(WidgetTester tester, String game, String to) async {
    await choose(tester, 'Another game', game);
    await tapVisible(tester, find.text('Edit or delete'));
    await tester.enterText(gameName, to);
    // Above the undo bar, which may cover the end of the settings.
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ReorderableListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  testWidgets('saving a game puts an end to the undo before it', (
    tester,
  ) async {
    final store = MemoryStore();
    await playEach(tester, store, {'Belote': 'Tom', 'Uno': 'Jan'});
    await choose(tester, 'Another game', 'Belote');
    await tapVisible(tester, find.text('Edit or delete'));
    await tapVisible(tester, find.text('Delete this game'));
    expect(find.text('Belote deleted'), findsOneWidget);

    // Bringing Belote back now would make two, and lose Jan's party.
    await rename(tester, 'Uno', 'Belote');
    expect(find.text('Undo'), findsNothing);
    expect([for (final g in ownGames(store)) g.name], ['Belote']);
    expect(find.text('Same party as last time\nJan'), findsOneWidget);
  });

  testWidgets('a game renamed onto another leaves nothing of it behind', (
    tester,
  ) async {
    final store = MemoryStore();
    await playEach(tester, store, {'Belote': 'Tom', 'Uno': 'Jan'});
    await rename(tester, 'Uno', 'bélote');
    expect([for (final g in ownGames(store)) g.name], ['bélote']);
    expect(find.text('Same party as last time\nJan'), findsOneWidget);
    expect(store.read(ScorePage.partiesKey), isNot(contains('Tom')));

    await tapVisible(tester, find.text('Edit or delete'));
    await tapVisible(tester, find.text('Delete this game'));
    expect(store.read(ScorePage.partiesKey), '{}');
  });

  testWidgets('saving a game keeps its place, playing it puts it first', (
    tester,
  ) async {
    final store = MemoryStore();
    await playEach(tester, store, {'Uno': 'Jan', 'Belote': 'Tom'});
    await rename(tester, 'Uno', 'Uno Flip');
    expect(
      [for (final g in ownGames(store)) g.name],
      ['Belote', 'Uno Flip'],
      reason: 'not played',
    );
    await begin(tester, ['Jan']);
    expect(
      [for (final g in ownGames(store)) g.name],
      ['Uno Flip', 'Belote'],
      reason: 'played',
    );
  });

  testWidgets('an own game is told apart from a built-in one of that name', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await settings(tester);
    await tester.enterText(gameNameOptional, 'Skyjo');
    await begin(tester, ['Léa']);
    expect(saved(store).known, isNull);
    await reopen(tester, store);
    expect(await listed(tester, 'Another game'), [
      'Another game',
      '— Your games —',
      'Skyjo',
      '— Built-in games —',
      '6 nimmt!',
      '7 Wonders',
      'Skyjo',
    ]);
    // Only the players' own can be deleted.
    await choose(tester, 'Another game', 'Skyjo');
    expect(find.text('Lowest wins · Ends at 100'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Your game')), findsNothing);
    expect(find.text('Edit or delete'), findsNothing);
    await tapVisible(tester, find.text('Edit'));
    expect(goalField, findsOneWidget);
    expect(find.text('Delete this game'), findsNothing);
    await tester.ensureVisible(find.text('Skyjo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skyjo'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'list of games');
    // A heading chooses nothing, and leaves the list open.
    await tester.tap(find.text('Your games'));
    await tester.pumpAndSettle();
    expect(find.text('Built-in games'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(DropdownMenuItem<Object?>).at(2),
        matching: find.text('Skyjo'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Highest wins · No limit'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Your game')), findsOneWidget);
    expect(find.text('Edit or delete'), findsOneWidget);
    await expectAccessible(tester, 'own game');
  });

  for (final width in [320.0, 360.0]) {
    testWidgets(
      'large text on a phone $width wide: own games keep their name',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final games = OwnGames([const OwnGame(name: 'Golf')]);
        await open(tester, MemoryStore({ScorePage.gamesKey: games.toJson()}));
        // Narrower than the phone it opens on.
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        void expectWhole(String where) {
          expect(tester.takeException(), isNull, reason: where);
          final name = tester.renderObject<RenderParagraph>(
            find.text('Golf').hitTestable(),
          );
          expect(
            name.size.width,
            greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity)),
            reason: where,
          );
        }

        await tapVisible(tester, find.text('Another game'));
        expectWhole('in the list');
        await tester.tap(find.text('Golf').hitTestable());
        await tester.pumpAndSettle();
        expectWhole('chosen');

        // The settings, down to both buttons.
        await tapVisible(tester, find.text('Edit or delete'));
        for (final button in ['Save', 'Delete this game']) {
          await tester.ensureVisible(find.text(button));
          await tester.pumpAndSettle();
          expect(find.text(button).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Delete this game'));
        await tester.pumpAndSettle();
        expect(find.text('Golf deleted'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('unreadable own games are left out', (tester) async {
    await open(tester, MemoryStore({ScorePage.gamesKey: '[{"name": 3}]'}));
    expect(await listed(tester, 'Another game'), [
      'Another game',
      '6 nimmt!',
      '7 Wonders',
      'Skyjo',
    ]);
  });

  testWidgets('every screen has readable text, and buttons easy to tap', (
    tester,
  ) async {
    await open(tester, MemoryStore());
    await choose(tester, 'Another game', 'Skyjo');
    for (final name in ['Léa', 'Hugo']) {
      await addHero(tester, name);
    }
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'party');
    await begin(tester, []);
    await expectAccessible(tester, 'Hall');
    await tester.tap(find.text('Enter the points'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Léa'), '100');
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'round sheet');
    await tester.tap(find.text('End the round'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'victory');
  });

  for (final width in [320.0, 415.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('who wins is written in full, $width wide, text at $scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, MemoryStore());
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        await settings(tester);
        for (final label in ['Highest wins', 'Lowest wins']) {
          final text = tester.getRect(find.text(label));
          // What the button draws, without the room around it for taps.
          final button = tester.getRect(
            find
                .ancestor(of: find.text(label), matching: find.byType(Material))
                .first,
          );
          expect(text.top, greaterThan(button.top));
          expect(text.bottom, lessThan(button.bottom));
        }
      });
    }
  }

  testWidgets('large text: every screen still fits', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(1080 / 2.6, 2400 / 2.6),
          textScaler: TextScaler.linear(2),
        ),
        child: localized(const ScorePage(), store: store),
      ),
    );
    await addHero(tester, 'Grand-mère Josette');
    await addHero(tester, 'Léa');
    final goal = find.widgetWithText(TextField, 'Game ends at (optional)');
    await settings(tester);
    await tester.enterText(goal, '5000');
    await tester.enterText(
      gameNameOptional,
      'Tournoi de belote du dimanche soir chez mamie',
    );
    // The field scrolls into view first.
    await tester.pumpAndSettle();
    await begin(tester, []);
    await tapVisible(tester, find.byTooltip('Change the score of Léa'));
    await tester.tap(find.text('+20'));
    await tester.pumpAndSettle();
    expect(find.text('20'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New party'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'New party'));
    await tester.pumpAndSettle();
    // The game just played stays chosen.
    await tapVisible(tester, find.text('Edit or delete'));
    await tapVisible(tester, find.text('Save'));
    await tapVisible(tester, find.text('Edit or delete'));
    await tapVisible(tester, find.text('Delete this game'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rounds: end one, undo it, read the score sheet', (tester) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa', 'Hugo']);
    expect(find.text('Round 1'), findsOneWidget);
    final endRound = find.widgetWithText(FilledButton, 'Next round');
    // Nothing to end yet.
    expect(tester.widget<FilledButton>(endRound).onPressed, isNull);

    await tester.tap(find.byTooltip('10 points more for Léa'));
    await tester.tap(find.byTooltip('5 points more for Hugo'));
    await tester.pump();
    expect(find.text('+10 this round'), findsOneWidget);
    expect(find.text('+5 this round'), findsOneWidget);

    // Léa's ✕ clears her round, and the bar can bring it back.
    await tester.tap(find.byTooltip('Clear the points of Léa this round'));
    await tester.pump();
    expect(find.text('+10 this round'), findsNothing);
    expect(saved(store).players[0].score, 0);
    expect(find.text('-10 for Léa'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.text('+10 this round'), findsOneWidget);
    expect(saved(store).players[0].score, 10);
    await tester.tap(endRound);
    await tester.pump();
    expect(find.text('Round 2'), findsOneWidget);
    expect(find.text('Round 1 ended'), findsOneWidget);
    // A new round starts clean: no points this round yet.
    expect(find.text('+10 this round'), findsNothing);
    expect(saved(store).round, 2);

    // Undo from the bar reopens the round.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.text('Round 1'), findsOneWidget);
    await tester.tap(endRound);
    await tester.pump();
    await tester.tap(find.byTooltip('One point less for Léa'));
    await tester.pump();

    await tester.tap(find.byTooltip('Score sheet'));
    await tester.pumpAndSettle();
    final sheet = find.byType(DataTable);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('Round 1'), findsOneWidget);
    expect(inSheet('Round 2 (now)'), findsOneWidget);
    expect(inSheet('+10'), findsOneWidget);
    expect(inSheet('+5'), findsOneWidget);
    expect(inSheet('-1'), findsOneWidget);
    expect(inSheet('9'), findsOneWidget);
    expect(inSheet('Total'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // The sheet is on the victory screen too.
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Score sheet'));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
  });

  testWidgets('a number of rounds: the last one ends the quest', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await addHero(tester, 'Léa');
    await addHero(tester, 'Hugo');
    final rounds = find.widgetWithText(
      TextField,
      'Number of rounds (optional)',
    );
    await settings(tester);
    await tester.enterText(rounds, '2');
    await begin(tester, []);
    expect(saved(store).rounds, 2);
    expect(find.text('Round 1 of 2'), findsOneWidget);

    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Next round'));
    await tester.pumpAndSettle();
    expect(find.text('Last round!'), findsOneWidget);
    // On the last round, the button at the bottom ends the quest.
    final endRound = find.widgetWithText(FilledButton, 'End the quest');

    await tester.tap(find.byTooltip('One point more for Hugo'));
    await tester.tap(find.byTooltip('One point more for Hugo'));
    await tester.pump();
    await tester.tap(endRound);
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    expect(saved(store).finished, isTrue);
    // The last score's undo bar does not follow onto the victory screen.
    expect(find.byType(SnackBar), findsNothing);

    // Ended too early: undo reopens the last round.
    await tester.tap(find.text('Undo the last change'));
    await tester.pumpAndSettle();
    expect(find.text('Last round!'), findsOneWidget);
    expect(saved(store).players[1].score, 2);
    expect(saved(store).finished, isFalse);
  });

  testWidgets('a quest is ended at any time, and says how it ends', (
    tester,
  ) async {
    Finder end() => find.widgetWithText(OutlinedButton, 'End');
    final store = MemoryStore({
      ScorePage.gameKey: ScoreGame(
        players: [
          Player(name: 'Léa', cat: 0),
          Player(name: 'Hugo', cat: 1),
        ],
        known: KnownGame.skyjo,
        goal: Goal.lowest,
        target: 100,
      ).toJson(),
    });
    await open(tester, store);
    expect(find.text('Lowest wins · Ends at 100'), findsOneWidget);
    // Nobody has a point yet: nothing to end.
    expect(tester.widget<OutlinedButton>(end()).onPressed, isNull);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('End the quest'), findsNothing);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // In the middle of a round, which can be resumed.
    await tester.tap(find.byTooltip('10 points more for Léa'));
    await tester.pump();
    expect(find.bySemanticsLabel('End the quest'), findsOneWidget);
    await tester.tap(end());
    await tester.pumpAndSettle();
    expect(find.text('Hugo triumphs!'), findsOneWidget);
    await tester.tap(find.text('Resume the quest'));
    await tester.pumpAndSettle();
    expect(find.text('+10 this round'), findsOneWidget);

    // In the round that ends the quest, a single button does it.
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.byTooltip('10 points more for Léa'));
      await tester.pump();
    }
    expect(find.text('Last round!'), findsOneWidget);
    expect(end(), findsNothing);
    expect(find.widgetWithText(FilledButton, 'End the quest'), findsOneWidget);
  });

  testWidgets('the last round can be left without a point', (tester) async {
    final game = ScoreGame(players: [Player(name: 'Léa', cat: 0)], rounds: 2)
      ..fileRound([5]);
    await open(tester, MemoryStore({ScorePage.gameKey: game.toJson()}));
    expect(find.text('Highest wins · 2 rounds'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'End the quest'));
    await tester.pumpAndSettle();
    expect(find.text('Léa triumphs!'), findsOneWidget);
    expect(find.text('Resume the quest'), findsOneWidget);
  });

  for (final width in [320.0, 359.0, 360.0, 415.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the Hall fits $width wide, text at $scale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final game = ScoreGame(
          players: [
            Player(name: 'Grand-mère Josette', cat: 0),
            Player(name: 'Hugo', cat: 1),
          ],
          known: KnownGame.skyjo,
          goal: Goal.lowest,
          target: 100,
        )..fileRound([5, 10]);
        await open(
          tester,
          MemoryStore({ScorePage.gameKey: game.toJson()}),
          locale: const Locale('fr'),
        );
        tester.view.physicalSize = Size(width, 700);
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        // The six buttons keep their size, side by side.
        final less = find.byTooltip('10 points de moins pour Hugo');
        final more = find.byTooltip('10 points de plus pour Hugo');
        await tester.ensureVisible(more);
        await tester.pumpAndSettle();
        expect(tester.getSize(more).width, 48);
        expect(tester.getRect(less).left, greaterThanOrEqualTo(0));
        expect(tester.getRect(more).right, lessThanOrEqualTo(width));
        await expectAccessible(tester, 'Hall');
        await tester.tap(find.text('Terminer'));
        await tester.pumpAndSettle();
        expect(find.textContaining('triomphe'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  /// The Hall in French, at [size] with text at [scale], where [last] is the
  /// last hero.
  Future<void> openHall(
    WidgetTester tester,
    Store store,
    Size size,
    double scale, {
    String last = 'Grand-mère Josette',
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final game = ScoreGame(
      players: [
        Player(name: 'Tom', cat: 0),
        Player(name: last, cat: 1),
      ],
      known: KnownGame.skyjo,
      goal: Goal.lowest,
      target: 100,
    )..fileRound([5, 10]);
    await store.write(ScorePage.gameKey, game.toJson());
    await open(tester, store, locale: const Locale('fr'));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
  }

  /// Scrolls the Hall to its end, from its top: the bar never covers it.
  Future<void> scrollToEnd(WidgetTester tester) async {
    final hall = tester.getRect(find.byType(SingleChildScrollView).first);
    await tester.dragFrom(
      hall.topCenter + const Offset(0, 40),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();
  }

  for (final (size, scale) in [
    (const Size(390, 844), 2.0),
    (const Size(360, 640), 1.3),
    (const Size(320, 568), 2.0),
    (const Size(320, 568), 1.0),
  ]) {
    testWidgets('the last hero scores again above the undo bar, '
        '$size, text at $scale', (tester) async {
      final store = MemoryStore();
      await openHall(tester, store, size, scale, last: 'Hugo');
      for (var i = 0; i < 2; i++) {
        await scrollToEnd(tester);
        await tester.tap(
          find.byTooltip('10 points de plus pour Hugo'),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
      }
      expect(saved(store).players.last.score, 30);
    });
  }

  for (final (from, to) in [
    (const Size(844, 390), const Size(390, 844)),
    (const Size(740, 360), const Size(360, 740)),
  ]) {
    testWidgets('the last hero scores again after a turn of the phone, $to', (
      tester,
    ) async {
      final store = MemoryStore();
      await openHall(tester, store, from, 2);
      final more = find.byTooltip('10 points de plus pour Grand-mère Josette');
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(saved(store).players.last.score, 20);

      tester.view.physicalSize = to;
      await tester.pumpAndSettle();
      await scrollToEnd(tester);
      await tester.tap(more, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(saved(store).players.last.score, 30);
    });
  }

  for (final gone in ['undone', 'swiped away', 'ended and resumed']) {
    testWidgets('the Hall is as short as before once the undo bar is $gone', (
      tester,
    ) async {
      final store = MemoryStore();
      const size = Size(360, 640);
      await openHall(tester, store, size, 1.3);
      double end() => tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent;
      final less = find.byTooltip('Un point de moins pour Tom');
      Future<void> score() async {
        await tester.ensureVisible(less);
        await tester.pumpAndSettle();
        await tester.tap(less);
        await tester.pumpAndSettle();
      }

      // The round is begun, and the bar gone with the page.
      await score();
      await tester.pumpWidget(const SizedBox());
      await open(tester, store, locale: const Locale('fr'));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
      final before = end();
      await score();
      final bar = tester.getSize(find.byType(SnackBar)).height;
      expect(end(), moreOrLessEquals(before + bar));

      switch (gone) {
        case 'undone':
          await tester.tap(find.text('Annuler'));
        case 'swiped away':
          await tester.drag(find.byType(SnackBar), const Offset(0, 200));
        default:
          await tester.tap(find.text('Terminer'));
          await tester.pumpAndSettle();
          final resume = find.text('Reprendre la quête');
          await tester.scrollUntilVisible(resume, 100);
          await tapVisible(tester, resume);
      }
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(end(), moreOrLessEquals(before));
    });
  }

  testWidgets('names of past heroes are suggested while typing', (
    tester,
  ) async {
    final heroes = Heroes()
      ..remember('Grand-mère', 7)
      ..remember('Léa', 3);
    final store = MemoryStore({ScorePage.heroesKey: heroes.toJson()});
    await open(tester, store);

    await tester.enterText(heroField, 'gr');
    await tester.pump();
    final suggestion = find.widgetWithText(ListTile, 'Grand-mère');
    expect(suggestion, findsOneWidget);
    await tester.tap(suggestion);
    await tester.pump();
    expect(find.widgetWithText(ListTile, 'Grand-mère'), findsOneWidget);
    expect(find.byTooltip('Remove Grand-mère'), findsOneWidget);

    // Known heroes first, then the choice to make a new one.
    await tester.enterText(heroField, 'Le');
    await tester.pump();
    expect(find.widgetWithText(ListTile, 'Léa'), findsOneWidget);
    expect(
      find.textContaining('New hero: Le', findRichText: true),
      findsOneWidget,
    );
    // Done adds what was typed, even when a name is suggested.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byTooltip('Remove Le'), findsOneWidget);

    // A known name, whatever its case and accents, is that hero, never a
    // new twin.
    await tester.enterText(heroField, 'LEA');
    await tester.pump();
    expect(find.textContaining('New hero', findRichText: true), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byTooltip('Remove Léa'), findsOneWidget);
    expect(find.byTooltip('Remove LEA'), findsNothing);
    // Already in the party: nothing to add, and the field is cleared.
    await tester.enterText(heroField, 'léa');
    await tester.pump();
    expect(find.textContaining('New hero', findRichText: true), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byTooltip('Remove Léa'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Léa'));
    await tester.pump();

    await tester.enterText(heroField, 'Tom');
    await tester.pump();
    await tester.tap(find.textContaining('New hero: Tom', findRichText: true));
    await tester.pump();
    expect(find.byTooltip('Remove Tom'), findsOneWidget);

    await tester.ensureVisible(find.text('Begin the quest'));
    await tester.pump();
    await tester.tap(find.text('Begin the quest'));
    await tester.pumpAndSettle();
    expect(saved(store).players.first.cat, 7);

    // Mid-quest too.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add player'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'LEA',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'Léa'));
    await tester.pumpAndSettle();
    expect(saved(store).players.last.name, 'Léa');
    expect(saved(store).players.last.cat, 3);
  });

  testWidgets('a past hero can be forgotten, and brought back', (tester) async {
    final heroes = Heroes()
      ..remember('Tom', 1)
      ..remember('Mamie', 7);
    final store = MemoryStore({ScorePage.heroesKey: heroes.toJson()});
    await open(tester, store);
    Heroes kept() => Heroes.fromJson(store.read(ScorePage.heroesKey)!);

    // Closing the list forgets nobody.
    await tester.tap(find.byTooltip('Forget a hero'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'heroes to forget');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(kept().names, ['Mamie', 'Tom']);

    await forget(tester, 'Mamie');
    expect(find.text('Mamie'), findsNothing);
    expect(find.text('Mamie forgotten'), findsOneWidget);
    expect(kept().names, ['Tom']);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.text('Mamie'), findsOneWidget);
    expect(kept().names, ['Mamie', 'Tom']);
    expect(kept().catOf('Mamie'), 7);
  });

  testWidgets('an undo bar does not outlive the score page', (tester) async {
    final store = MemoryStore();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localized(
        // A home with its own Scaffold, like the app's, where a stray
        // bar would show.
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const ScorePage()),
              ),
              child: const Text('Scores'),
            ),
          ),
        ),
        store: store,
      ),
    );
    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    await begin(tester, ['Léa']);
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Undo'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(saved(store).players.single.score, 1);
  });

  testWidgets('undoing from the top bar takes the undo bar away', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await begin(tester, ['Léa']);
    await tester.tap(find.byTooltip('One point more for Léa'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('5 points more for Léa'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithIcon(IconButton, Icons.undo));
    await tester.pumpAndSettle();
    // The bar told of the +5 just undone; its Undo would take the +1.
    expect(find.byType(SnackBar), findsNothing);
    expect(saved(store).players.single.score, 1);
  });

  for (final goal in Goal.values) {
    testWidgets('a hero joining mid-quest takes their place (${goal.name})', (
      tester,
    ) async {
      // Tom is behind 0 either way when the first round ends.
      final game =
          ScoreGame(
              players: [Player(name: 'Tom', cat: 0)],
              goal: goal,
            )
            ..add(0, goal == Goal.highest ? -1 : 1)
            ..endRound()
            ..add(0, goal == Goal.highest ? -1 : 1);
      await open(tester, MemoryStore({ScorePage.gameKey: game.toJson()}));
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add player'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Ann');
      await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
      await tester.pumpAndSettle();
      // At the end of the table until the round ends.
      expect(shownOrder(tester, ['Tom', 'Ann']), ['Tom', 'Ann']);
      await tester.tap(find.text('Next round'));
      await tester.pumpAndSettle();
      expect(shownOrder(tester, ['Tom', 'Ann']), ['Ann', 'Tom']);
    });
  }

  testWidgets('the score pad fits above the keyboard on a phone on its side', (
    tester,
  ) async {
    final game = ScoreGame(players: [Player(name: 'Léa', cat: 0)]);
    final store = MemoryStore({ScorePage.gameKey: game.toJson()});
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(const ScorePage(), store: store));
    await tester.tap(find.byTooltip('Change the score of Léa'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '7');
    await tester.ensureVisible(find.text('Subtract'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subtract'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(saved(store).players.single.score, -7);
  });

  testWidgets('unreadable past heroes still let a quest begin', (tester) async {
    final store = MemoryStore({ScorePage.heroesKey: '{broken'});
    await open(tester, store);
    await begin(tester, ['Léa']);
    expect(find.text('Hall of Legends'), findsOneWidget);
  });

  testWidgets('victory gives tied heroes the same place', (tester) async {
    final game =
        ScoreGame(
            players: [
              Player(name: 'Ann', cat: 0),
              Player(name: 'Bob', cat: 1),
              Player(name: 'Cy', cat: 2),
            ],
          )
          ..add(0, 10)
          ..add(1, 10)
          ..add(2, 5)
          ..finished = true;
    await open(tester, MemoryStore({ScorePage.gameKey: game.toJson()}));
    expect(find.text('1. Ann'), findsOneWidget);
    expect(find.text('1. Bob'), findsOneWidget);
    expect(find.text('3. Cy'), findsOneWidget);
  });

  testWidgets('after the last round, no resuming past it', (tester) async {
    final game = ScoreGame(players: [Player(name: 'Léa', cat: 0)], rounds: 1)
      ..add(0, 1)
      ..endRound()
      ..finished = true;
    final store = MemoryStore({ScorePage.gameKey: game.toJson()});
    await open(tester, store);
    expect(find.text('Léa triumphs!'), findsOneWidget);
    expect(find.text('Resume the quest'), findsNothing);

    // Undo the last change reopens the last round instead.
    await tester.tap(find.text('Undo the last change'));
    await tester.pumpAndSettle();
    expect(find.text('Last round!'), findsOneWidget);
    expect(saved(store).players.single.score, 1);
  });
}
