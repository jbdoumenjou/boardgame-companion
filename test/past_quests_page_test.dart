import 'dart:convert';

import 'package:boardgame_companion/features/score/games.dart';
import 'package:boardgame_companion/features/score/past_quests.dart';
import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:boardgame_companion/features/score/score_page.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';
import 'past_quests_test.dart' show quest;

Future<void> open(
  WidgetTester tester,
  Store store, {
  Locale locale = const Locale('en'),
  DateTime Function()? now,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    localized(
      // Another key: a new page, as when the app starts again.
      ScorePage(key: UniqueKey(), now: now ?? DateTime.now),
      store: store,
      locale: locale,
    ),
  );
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

MemoryStore kept(List<ScoreGame> quests) =>
    MemoryStore({ScorePage.pastKey: PastQuests(quests).toJson()});

PastQuests saved(Store store) =>
    PastQuests.fromJson(store.read(ScorePage.pastKey)!);

/// The phone's storage without room for past quests: like the real one, it
/// reads back until the app closes even what it could not put on [disk].
class NoRoomStore extends MemoryStore {
  NoRoomStore(Map<String, String> super.values) : disk = {...values};

  final Map<String, String> disk;
  var full = true;

  @override
  Future<void> write(String key, String value) async {
    await super.write(key, value);
    if (full && key == ScorePage.pastKey) throw Exception('full');
    disk[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    await super.remove(key);
    disk.remove(key);
  }
}

/// Each card's texts: the game, the date and the scores.
List<String> cards(WidgetTester tester) => [
  for (final card in find.byType(Card).evaluate())
    [
      for (final text
          in find
              .descendant(
                of: find.byWidget(card.widget),
                matching: find.byType(Text),
              )
              .evaluate())
        (text.widget as Text).data,
    ].join(' | '),
];

void main() {
  /// Plays a round of Skyjo that ends the quest, from its Hall.
  Future<void> play(WidgetTester tester, Map<String, int> points) async {
    await tap(tester, find.text('Enter the points'));
    for (final MapEntry(key: name, value: n) in points.entries) {
      await tester.enterText(find.widgetWithText(TextField, name), '$n');
    }
    await tester.pumpAndSettle();
    await tap(tester, find.text('End the round'));
  }

  testWidgets('two Skyjo quests are kept with their wins, after a restart', (
    tester,
  ) async {
    final store = MemoryStore();
    var now = DateTime(2026, 12, 26, 23, 50);
    await open(tester, store, now: () => now);
    for (final name in ['Léa', 'Tom']) {
      await tester.enterText(
        find.widgetWithText(TextField, 'Player name'),
        name,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
    await tap(tester, find.text('Another game'));
    await tap(tester, find.text('Skyjo').last);
    await tap(tester, find.text('Begin the quest'));

    await play(tester, {'Léa': 12, 'Tom': 100});
    expect(find.text('First win at Skyjo'), findsOneWidget);
    // Still open to a correction: kept once it is left, dated of its end.
    expect(store.read(ScorePage.pastKey), isNull);
    now = DateTime(2026, 12, 27, 0, 10);
    await tap(tester, find.text('Rematch'));

    await play(tester, {'Léa': 20, 'Tom': 101});
    expect(find.text('2nd win at Skyjo'), findsOneWidget);
    await open(tester, store, now: () => DateTime(2027));
    expect(find.text('2nd win at Skyjo'), findsOneWidget);
    await tap(tester, find.text('New party'));

    await open(tester, store);
    await tap(tester, find.text('Records'));
    expect(cards(tester), [
      'Skyjo | Dec 27, 2026 | Léa 20 · Tom 101',
      'Skyjo | Dec 26, 2026 | Léa 12 · Tom 100',
    ]);
    expect(find.bySemanticsLabel('Léa, 2 wins out of 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Tom, 0 wins out of 2'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing, reason: 'a single game');
  });

  testWidgets('a corrected quest is kept once; an unfinished one is not', (
    tester,
  ) async {
    final store = MemoryStore({
      ScorePage.gameKey: quest({
        'Léa': 12,
        'Tom': 100,
      }, known: KnownGame.skyjo).toJson(),
    });
    await open(tester, store, now: () => DateTime(2026, 12, 28));
    await tap(tester, find.text('Undo the last change'));
    expect(
      ScoreGame.fromJson(store.read(ScorePage.gameKey)!).finishedAt,
      isNull,
    );
    await play(tester, {'Léa': 100, 'Tom': 12});
    await tap(tester, find.text('Rematch'));
    expect(saved(store).all.single.finishedAt, DateTime(2026, 12, 28));
    expect(saved(store).all.single.winners, [1]);

    // The rematch, left after a point.
    await tap(tester, find.byTooltip('One point more for Léa'));
    await tap(tester, find.byIcon(Icons.more_vert));
    await tap(tester, find.text('New party'));
    await tap(tester, find.widgetWithText(FilledButton, 'New party'));
    expect(saved(store).all, hasLength(1));
  });

  testWidgets('a quest ended without a point is not kept', (tester) async {
    // As earlier versions could.
    final game = ScoreGame(
      players: [
        Player(name: 'Léa', cat: 0),
        Player(name: 'Tom', cat: 1),
      ],
    )..finished = true;
    final store = MemoryStore({ScorePage.gameKey: game.toJson()});
    await open(tester, store);
    await tap(tester, find.text('New party'));
    await tap(tester, find.text('Records'));
    expect(
      find.text('Your finished quests will be kept here.'),
      findsOneWidget,
    );
    expect(store.read(ScorePage.pastKey), isNull);
  });

  testWidgets('a quest finished with an earlier version is kept when left', (
    tester,
  ) async {
    final store = MemoryStore({
      ScorePage.gameKey:
          '{"goal":"highest","target":null,"finished":true,'
          '"players":[{"name":"Léa","cat":0,"score":5},'
          '{"name":"Tom","cat":1,"score":3}],"history":[[0,5],[1,3]]}',
    });
    await open(tester, store, now: () => DateTime(2026, 12, 28));
    // Any game: the wins of every game count.
    expect(find.text('First win'), findsOneWidget);
    await tap(tester, find.text('New party'));
    await tap(tester, find.text('Records'));
    expect(cards(tester), ['Unnamed game | Dec 28, 2026 | Léa 5 · Tom 3']);
  });

  testWidgets('no count of wins for tied winners, or alone', (tester) async {
    for (final scores in [
      {'Léa': 5, 'Tom': 5},
      {'Léa': 5},
    ]) {
      await open(
        tester,
        MemoryStore({ScorePage.gameKey: quest(scores).toJson()}),
      );
      expect(find.textContaining(' win'), findsNothing);
    }
  });

  testWidgets('choosing a game shows its wins and quests only', (tester) async {
    await open(
      tester,
      kept([
        quest({'Léa': 1, 'Tom': 9}, known: KnownGame.skyjo),
        quest({'Léa': 1, 'Tom': 9}, own: 'Skyjo'),
        quest({'Léa': 9, 'Arya': 9}),
      ]),
    );
    await tap(tester, find.text('Records'));
    expect(cards(tester), hasLength(3));
    expect(find.bySemanticsLabel('Léa, 2 wins out of 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Léa and Arya triumph!'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('Léa and Arya triumph!')),
      findsOneWidget,
      reason: 'a card says who won',
    );

    // The players' own Skyjo is told apart by its bookmark.
    await tap(
      tester,
      find.ancestor(
        of: find.byIcon(Icons.bookmark),
        matching: find.byType(ChoiceChip),
      ),
    );
    expect(cards(tester), ['Skyjo | Dec 27, 2026 | Tom 9 · Léa 1']);
    expect(find.bySemanticsLabel('Tom, 1 win out of 1'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Arya,')), findsNothing);

    await tap(tester, find.text('All games'));
    expect(cards(tester), hasLength(3));
  });

  testWidgets('a quest opens on its score sheet, is deleted, and comes back', (
    tester,
  ) async {
    final store = kept([
      quest({'Léa': 1, 'Tom': 9}, known: KnownGame.skyjo),
      quest({'Léa': 7, 'Tom': 3}, own: 'Belote'),
    ]);
    await open(tester, store);
    await tap(tester, find.text('Records'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Belote'));
    await tap(tester, find.byType(Card));
    expect(find.text('Belote · Dec 27, 2026'), findsOneWidget);
    expect(find.text('Score sheet'), findsOneWidget);
    expect(find.text('+7'), findsOneWidget);
    await expectAccessible(tester, 'past score sheet');

    await tap(tester, find.text('Delete this quest'));
    // No Belote left: all games again.
    expect(cards(tester), ['Skyjo | Dec 27, 2026 | Léa 1 · Tom 9']);
    expect(saved(store).all, hasLength(1));

    await tap(tester, find.text('Undo'));
    expect(cards(tester), ['Belote | Dec 27, 2026 | Léa 7 · Tom 3']);
    expect(saved(store).all.last.ownName, 'Belote');

    // Closing the sheet deletes nothing.
    await tap(tester, find.byType(Card));
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(saved(store).all, hasLength(2));
  });

  testWidgets(
    'a quest ended in the middle of a round has no round in progress',
    (tester) async {
      final game = ScoreGame(players: [Player(name: 'Léa', cat: 0)])
        ..add(0, 5)
        ..finished = true
        ..finishedAt = DateTime(2026, 12, 27);
      await open(tester, kept([game]));
      await tap(tester, find.text('Records'));
      expect(find.text('Wins'), findsNothing, reason: 'nobody to win against');
      await tap(tester, find.byType(Card));
      expect(find.text('Round 1'), findsOneWidget);
    },
  );

  testWidgets('past quests follow an own game that is renamed', (tester) async {
    final store = kept([
      quest({'Léa': 7, 'Tom': 3}, own: 'Tarrot'),
    ]);
    await store.write(
      ScorePage.gamesKey,
      OwnGames([const OwnGame(name: 'Tarrot')]).toJson(),
    );
    await open(tester, store);
    await tap(tester, find.text('Another game'));
    await tap(tester, find.text('Tarrot').last);
    await tap(tester, find.text('Edit or delete'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Name of the game'),
      'Tarot',
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    expect(saved(store).all.single.ownName, 'Tarot');
  });

  testWidgets('unreadable past quests start over, a full storage goes on', (
    tester,
  ) async {
    await open(tester, FullStore({ScorePage.pastKey: '{broken'}));
    await tap(tester, find.text('Records'));
    expect(
      find.text('Your finished quests will be kept here.'),
      findsOneWidget,
    );
    await expectAccessible(tester, 'no past quests');
  });

  testWidgets('an unreadable past quest does not take the others away', (
    tester,
  ) async {
    final quests = [
      for (final hero in ['Léa', 'Tom']) quest({hero: 12, 'Arya': 30}),
    ];
    final past = jsonDecode(PastQuests(quests).toJson()) as List;
    final odd = {...past[1] as Map<String, dynamic>}..remove('players');
    final store = MemoryStore({
      ScorePage.pastKey: jsonEncode([past[0], odd]),
      ScorePage.gameKey: quest({
        'Léa': 12,
        'Hugo': 100,
      }, known: KnownGame.skyjo).toJson(),
    });
    await open(tester, store);
    await tester.pumpAndSettle();
    await tap(tester, find.text('New party'));
    await tap(tester, find.text('Records'));
    expect(find.text('Skyjo'), findsWidgets);
    expect(find.textContaining('Arya 30'), findsOneWidget);

    // Deleting another quest keeps it too.
    await tap(tester, find.textContaining('Arya 30'));
    await tap(tester, find.text('Delete this quest'));
    final written = jsonDecode(store.read(ScorePage.pastKey)!) as List;
    expect(written, hasLength(2));
    expect(written.last, odd);
  });

  group('no room to keep a finished quest:', () {
    const notKept = 'This quest could not be kept: the storage may be full.';
    late NoRoomStore store;

    Future<void> finish(WidgetTester tester) async {
      store = NoRoomStore({
        ScorePage.gameKey: quest({
          'Léa': 12,
          'Tom': 100,
        }, known: KnownGame.skyjo).toJson(),
      });
      await open(tester, store);
    }

    for (final button in ['New party', 'Rematch']) {
      testWidgets('$button waits, and keeps it once there is', (tester) async {
        await finish(tester);
        for (var i = 0; i < 2; i++) {
          await tap(tester, find.text(button));
          expect(find.text(notKept), findsOneWidget);
          await expectAccessible(tester, 'quest not kept');
          await tap(tester, find.text('Cancel'));
        }
        expect(find.text('First win at Skyjo'), findsOneWidget);

        // Back to the page, then after a restart: still there, once.
        for (final next in [store, MemoryStore(store.disk)]) {
          await open(tester, next);
          expect(find.text('First win at Skyjo'), findsOneWidget);
        }
        store.full = false;
        await open(tester, store);
        await tap(tester, find.text(button));
        expect(find.text(notKept), findsNothing);
        expect(find.text('First win at Skyjo'), findsNothing);
        final past = PastQuests.fromJson(store.disk[ScorePage.pastKey]!);
        expect(past.all.single.winners, [0]);
        final game = store.disk[ScorePage.gameKey];
        expect(
          game == null ? null : ScoreGame.fromJson(game).finished,
          button == 'Rematch' ? isFalse : isNull,
        );
      });
    }

    testWidgets('the players can leave anyway', (tester) async {
      await finish(tester);
      await tap(tester, find.text('New party'));
      await tap(tester, find.text('Leave anyway'));
      expect(find.text('Summon the party'), findsOneWidget);
      expect(store.disk, isNot(contains(ScorePage.gameKey)));
      // In the records until the app closes.
      await open(tester, store);
      await tap(tester, find.text('Records'));
      expect(cards(tester), hasLength(1));
    });

    testWidgets('the question fits 320 wide, and the quest can be corrected', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await finish(tester);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('New party'), 100);
      await tap(tester, find.text('New party'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('Cancel'));
      tester.view.physicalSize = const Size(415, 923);
      await tap(tester, find.text('Undo the last change'));
      expect(
        ScoreGame.fromJson(store.disk[ScorePage.gameKey]!).finished,
        isFalse,
      );
      expect(store.disk, isNot(contains(ScorePage.pastKey)));
    });

    for (final leaves in ['before', 'after']) {
      testWidgets('a quest corrected $leaves Scores is left and opened again '
          'is kept once', (tester) async {
        await finish(tester);
        await tap(tester, find.text('New party'));
        await tap(tester, find.text('Cancel'));
        if (leaves == 'after') await open(tester, store);
        await tap(tester, find.text('Undo the last change'));
        if (leaves == 'before') await open(tester, store);
        await play(tester, {'Léa': 100, 'Tom': 12});
        store.full = false;
        await tap(tester, find.text('New party'));
        final past = PastQuests.fromJson(store.disk[ScorePage.pastKey]!);
        expect(
          [for (final q in past.all) q.winners],
          [
            [1],
          ],
        );
      });
    }
  });

  for (final corrected in [false, true]) {
    testWidgets('the app closed just as a quest was kept: it is kept once, '
        'corrected: $corrected', (tester) async {
      final played = quest({'Léa': 12, 'Tom': 100}, known: KnownGame.skyjo);
      final store = kept([
        played,
        quest({'Arya': 1}),
      ]);
      await store.write(ScorePage.gameKey, played.toJson());
      await open(tester, store);
      expect(find.text('First win at Skyjo'), findsOneWidget);
      if (corrected) {
        await tap(tester, find.text('Undo the last change'));
        await play(tester, {'Léa': 100, 'Tom': 12});
        expect(find.text('First win at Skyjo'), findsOneWidget);
      }
      await tap(tester, find.text('New party'));
      expect(
        [for (final q in saved(store).all) q.winners],
        [
          [if (corrected) 1 else 0],
          [0],
        ],
      );
    });
  }

  testWidgets('victory counts the wins the records will show', (tester) async {
    final store = kept([
      for (var i = 1; i < PastQuests.limit; i++) quest({'Arya': 1}),
      quest({'Léa': 1, 'Tom': 9}, known: KnownGame.skyjo),
    ]);
    await store.write(
      ScorePage.gameKey,
      quest({'Léa': 12, 'Tom': 100}, known: KnownGame.skyjo).toJson(),
    );
    await open(tester, store);
    // The oldest win goes as this one comes.
    expect(find.text('First win at Skyjo'), findsOneWidget);
    await tap(tester, find.text('New party'));
    await tap(tester, find.text('Records'));
    expect(find.bySemanticsLabel('Léa, 1 win out of 1'), findsOneWidget);
  });

  testWidgets('a past quest without a date is shown without it', (
    tester,
  ) async {
    await open(
      tester,
      kept([
        quest({'Léa': 1, 'Tom': 9}, own: 'Belote')..finishedAt = null,
        quest({'Léa': 1, 'Tom': 9}),
      ]),
    );
    await tap(tester, find.text('Records'));
    expect(cards(tester), [
      'Belote | Tom 9 · Léa 1',
      'Unnamed game | Dec 27, 2026 | Tom 9 · Léa 1',
    ]);
    await tap(tester, find.byType(Card).first);
    expect(find.text('Score sheet'), findsOneWidget);
    expect(find.text('Belote'), findsWidgets);
  });

  final many = [
    quest({
      'Grand-mère Josette': 1005,
      'Léa': 1005,
      'Tom': 1005,
      'Arya': 1005,
    }, own: 'Tournoi de belote du dimanche soir'),
    for (var i = 0; i < 9; i++)
      quest({
        'Léa': i,
        'Tom': 9,
        'Saori': 4,
        'Hugo': 1,
      }, known: KnownGame.skyjo),
    quest({'Léa': 9, 'Arya': 9}),
  ];

  for (final width in [320.0, 415.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('fits $width wide, text at $scale, in French too', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, kept(many), locale: const Locale('fr'));
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();
        await tap(tester, find.text('Palmarès'));
        await expectAccessible(tester, 'records');
        final last = find.ancestor(
          of: find.text('Jeu sans nom'),
          matching: find.byType(Card),
        );
        await tester.scrollUntilVisible(
          last,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tap(tester, last);
        await tap(tester, find.text('Supprimer cette quête'));
        expect(find.text('Quête supprimée'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
