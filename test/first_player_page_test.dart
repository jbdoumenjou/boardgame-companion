import 'dart:math';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/first_player_page.dart';
import 'package:boardgame_companion/features/first_player/cat_painter.dart';
import 'package:boardgame_companion/features/first_player/picker_painter.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  Future<void> openPicker(WidgetTester tester, {Store? store}) => tester
      .pumpWidget(localized(FirstPlayerPage(random: Random(42)), store: store));

  /// The turn order on the screen, by finger; empty when it does not show.
  Map<int, int> places(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map(
        (w) => switch (w.painter) {
          final CatPainter p => p.places,
          final PickerPainter p => p.places,
          _ => null,
        },
      )
      .nonNulls
      .single;

  testWidgets('picks a first player 2 seconds after the last change', (
    tester,
  ) async {
    await openPicker(tester);
    expect(
      find.text('Every player puts a finger on the screen'),
      findsOneWidget,
    );
    expect(readAloud(), isEmpty);

    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    await tester.pump();
    expect(find.text('Waiting for more players…'), findsOneWidget);

    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.bySemanticsLabel('2 players, picking soon'), findsOneWidget);

    // A third player joins late: the countdown starts again.
    final c = await tester.startGesture(const Offset(200, 500), pointer: 3);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.bySemanticsLabel('First player picked'), findsNothing);
    expect(readAloud(), ['3 players, picking soon']);

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    expect(readAloud(), ['First player picked']);

    for (final g in [a, b, c]) {
      await g.up();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    expect(find.text('Touch the screen for a new round'), findsOneWidget);

    // A new touch starts a new round.
    final d = await tester.startGesture(const Offset(150, 150), pointer: 4);
    await tester.pump();
    expect(find.bySemanticsLabel('1 player'), findsOneWidget);
    await d.up();
  });

  testWidgets('a lone finger never gets picked', (tester) async {
    await openPicker(tester);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    await tester.pump(const Duration(seconds: 5));
    expect(find.bySemanticsLabel('First player picked'), findsNothing);
    await a.up();
  });

  testWidgets('lifting a finger restarts the countdown', (tester) async {
    await openPicker(tester);
    final gestures = [
      for (var i = 0; i < 3; i++)
        await tester.startGesture(Offset(100.0 + i * 100, 300), pointer: i),
    ];
    await tester.pump(const Duration(milliseconds: 1500));
    await gestures.removeLast().up();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.bySemanticsLabel('First player picked'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    for (final g in gestures) {
      await g.up();
    }
  });

  testWidgets('moving a finger does not restart the countdown', (tester) async {
    await openPicker(tester);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1500));
    await a.moveBy(const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
    await a.up();
    await b.up();
  });

  testWidgets('shows the turn order when asked, and remembers it', (
    tester,
  ) async {
    final store = MemoryStore();
    await openPicker(tester, store: store);
    Future<void> pickThree() async {
      final gestures = [
        for (var i = 1; i <= 3; i++)
          await tester.startGesture(Offset(100.0 * i, 300), pointer: i),
      ];
      await tester.pump(const Duration(milliseconds: 2100));
      for (final g in gestures) {
        await g.up();
      }
      await tester.pump(const Duration(milliseconds: 800));
    }

    // Off at first: the first player alone, and a new round right away.
    await pickThree();
    expect(places(tester), isEmpty);
    expect(readAloud(), ['First player picked']);
    expect(find.text('Touch the screen for a new round'), findsOneWidget);

    // Turned on, the same round shows its order.
    await tester.tap(find.byTooltip('Turn order'));
    await tester.pump();
    expect(places(tester).keys, unorderedEquals([1, 2, 3]));
    expect(places(tester).values, unorderedEquals([1, 2, 3]));
    expect(readAloud(), ['Turn order picked']);

    // The choice is kept for the next time the screen opens.
    await tester.pumpWidget(const SizedBox());
    await openPicker(tester, store: store);
    await pickThree();
    final order = places(tester);
    expect(order.values, unorderedEquals([1, 2, 3]));

    // It stays long enough to read, whatever touches the screen.
    expect(find.text('Touch the screen for a new round'), findsNothing);
    final early = await tester.startGesture(const Offset(200, 500));
    await early.up();
    await tester.pump(_frame);
    expect(places(tester), order);
    await tester.pump(CatBattle.orderDuration);
    expect(find.text('Touch the screen for a new round'), findsOneWidget);

    // Turned off, the first player shows alone again.
    await tester.tap(find.byTooltip('Turn order'));
    await tester.pump();
    expect(places(tester), isEmpty);
    expect(store.read(FirstPlayerPage.orderKey), 'off');
  });

  group('cat battle', () {
    Future<void> openCatBattle(WidgetTester tester) async {
      await openPicker(tester);
      await tester.tap(find.byTooltip('Cat battle'));
      await tester.pump();
      expect(find.textContaining('summon a cat warrior'), findsOneWidget);
    }

    testWidgets('the cats fight, then the first player is shown', (
      tester,
    ) async {
      await openCatBattle(tester);
      final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
      final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
      await tester.pump(const Duration(milliseconds: 2100));
      expect(find.bySemanticsLabel('Cat battle in progress'), findsOneWidget);

      // Players lift their fingers to watch: no new round, no buttons yet.
      await a.up();
      await b.up();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Touch the screen for a new round'), findsNothing);
      expect(find.byTooltip('Cat battle'), findsNothing);
      expect(readAloud(), ['Cat battle in progress']);

      // A touch during the battle does not start a new round.
      final c = await tester.startGesture(const Offset(200, 300), pointer: 3);
      await tester.pump();
      await c.up();
      expect(find.bySemanticsLabel('Cat battle in progress'), findsOneWidget);

      // Two cats: at most two dodges and one knock-out, then the victory.
      final longest = CatBattle.stepDuration * 3 + CatBattle.victoryDuration;
      for (var t = Duration.zero; t < longest; t += _frame) {
        await tester.pump(_frame);
      }
      expect(find.bySemanticsLabel('First player picked'), findsOneWidget);
      expect(readAloud(), ['First player picked']);
      expect(find.text('Touch the screen for a new round'), findsOneWidget);
      expect(places(tester), isEmpty);

      // Who is second? The button shows the order of this very battle.
      await tester.tap(find.byTooltip('Turn order'));
      await tester.pump();
      expect(places(tester).values, unorderedEquals([1, 2]));

      // The next touch starts a new round with cats.
      final d = await tester.startGesture(const Offset(150, 150), pointer: 4);
      await tester.pump();
      expect(find.bySemanticsLabel('1 player'), findsOneWidget);
      await d.up();
    });

    testWidgets('the turn order stays a while, then until a new round', (
      tester,
    ) async {
      await openCatBattle(tester);
      await tester.tap(find.byTooltip('Turn order'));
      await tester.pump();
      final gestures = [
        for (var i = 1; i <= 4; i++)
          await tester.startGesture(Offset(100, 100.0 * i), pointer: i),
      ];
      await tester.pump(const Duration(milliseconds: 2100));
      for (final g in gestures) {
        await g.up();
      }
      expect(places(tester), isEmpty);
      // Four cats: at most two dodges and three knock-outs.
      for (
        var t = Duration.zero;
        places(tester).isEmpty && t < CatBattle.stepDuration * 6;
        t += _frame
      ) {
        await tester.pump(_frame);
      }
      final order = places(tester);
      expect(order.keys, unorderedEquals([1, 2, 3, 4]));
      expect(order.values, unorderedEquals([1, 2, 3, 4]));

      // A touch right after the victory does not clear it.
      await tester.pump(CatBattle.victoryDuration);
      final early = await tester.startGesture(const Offset(200, 300));
      await early.up();
      await tester.pump(_frame);
      expect(places(tester), order);

      await tester.pump(CatBattle.orderDuration);
      expect(find.text('Touch the screen for a new round'), findsOneWidget);
      expect(places(tester), order);
      final next = await tester.startGesture(const Offset(200, 300));
      await tester.pump(_frame);
      expect(places(tester), isEmpty);
      await next.up();
    });

    testWidgets('fights on the whole screen once fingers are lifted', (
      tester,
    ) async {
      await openCatBattle(tester);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final canvas = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is CatPainter,
      );
      final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
      final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
      await tester.pump(const Duration(milliseconds: 2100));
      expect(tester.getSize(canvas), screen);

      // Lifting every finger brings the Back button back mid-battle.
      await a.up();
      await b.up();
      await tester.pump();
      expect(find.bySemanticsLabel('Cat battle in progress'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(tester.getSize(canvas), screen);
      expect(tester.getTopLeft(find.byTooltip('Back')).dy, lessThan(50));
    });

    testWidgets('switching the mode clears the last result', (tester) async {
      await openCatBattle(tester);
      final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
      final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
      await tester.pump(const Duration(milliseconds: 2100));
      await a.up();
      await b.up();
      await tester.pump(const Duration(seconds: 10));
      expect(find.bySemanticsLabel('First player picked'), findsOneWidget);

      await tester.tap(find.byTooltip('Cat battle'));
      await tester.pump();
      expect(
        find.text('Every player puts a finger on the screen'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('0 players'), findsOneWidget);
    });
  });

  group('with animations removed', () {
    RoundPainter painter(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<RoundPainter>()
        .single;

    /// Whether the result shows in full: the winner, or the end of the fight.
    bool shown(WidgetTester tester) => switch (painter(tester)) {
      final CatPainter p =>
        p.battle != null && p.battleTime >= p.battle!.duration,
      final PickerPainter p => p.winner != null && p.reveal == 1,
      _ => false,
    };

    testWidgets('turned on while the order is read, it adds no wait', (
      tester,
    ) async {
      await openPicker(tester);
      await tester.tap(find.byTooltip('Turn order'));
      await tester.pump();
      final a = await tester.startGesture(const Offset(100, 200));
      final b = await tester.startGesture(const Offset(300, 400));
      await tester.pump(const Duration(milliseconds: 2100));
      await a.up();
      await b.up();
      await tester.pump(const Duration(milliseconds: 1200));
      removeAnimations(tester);
      await tester.pump();
      expect(find.text('Touch the screen for a new round'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.text('Touch the screen for a new round'), findsOneWidget);
    });

    for (final cats in [false, true]) {
      testWidgets('nothing moves but the countdown, then the winner shows at '
          'once, cats: $cats', (tester) async {
        removeAnimations(tester);
        final felt = vibrations(tester);
        await openPicker(tester);
        if (cats) await tester.tap(find.byTooltip('Cat battle'));
        await tester.pump();
        final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
        await tester.pump(_frame);
        final alone = drawn<RoundPainter>(tester);
        await tester.pump(_frame);
        expect(drawn<RoundPainter>(tester), alone);

        final fingers = [
          a,
          for (var i = 2; i <= 6; i++)
            await tester.startGesture(Offset(60.0 * i, 80.0 * i), pointer: i),
        ];
        await tester.pump(_frame);
        final before = drawn<RoundPainter>(tester);
        await tester.pump(const Duration(seconds: 1));
        final after = drawn<RoundPainter>(tester);
        bool ring(String call) => call.contains('drawArc');
        expect(after.where(ring), isNot(before.where(ring)));
        expect(
          after.where((call) => !ring(call)),
          before.where((call) => !ring(call)),
        );
        expect(readAloud(), ['6 players, picking soon']);
        felt.clear();

        await tester.pump(const Duration(milliseconds: 950));
        expect(shown(tester), isTrue);
        expect(readAloud(), ['First player picked']);
        final picked = drawn<RoundPainter>(tester);
        await tester.pump(_frame);
        expect(drawn<RoundPainter>(tester), picked);
        // The pick alone, without the blows of a fight nobody sees.
        expect(felt, ['heavyImpact']);
        for (final f in fingers) {
          await f.up();
        }
        await tester.pump();
        expect(find.text('Touch the screen for a new round'), findsOneWidget);
      });

      testWidgets('the turn order still has its time to be read, '
          'cats: $cats', (tester) async {
        removeAnimations(tester);
        await openPicker(tester);
        if (cats) await tester.tap(find.byTooltip('Cat battle'));
        await tester.tap(find.byTooltip('Turn order'));
        await tester.pump();
        final fingers = [
          for (var i = 1; i <= 3; i++)
            await tester.startGesture(Offset(100.0 * i, 300), pointer: i),
        ];
        await tester.pump(const Duration(milliseconds: 2100));
        expect(shown(tester), isTrue);
        final order = places(tester);
        expect(order.values, unorderedEquals([1, 2, 3]));
        for (final f in fingers) {
          await f.up();
        }

        // A touch by mistake does not clear it.
        await tester.pump(const Duration(seconds: 1));
        final early = await tester.startGesture(const Offset(200, 500));
        await early.up();
        await tester.pump();
        expect(places(tester), order);
        expect(readAloud(), ['Turn order picked']);

        await tester.pump(CatBattle.orderDuration);
        expect(find.text('Touch the screen for a new round'), findsOneWidget);
        // The next round shows nothing of this one.
        final next = await tester.startGesture(
          const Offset(200, 500),
          pointer: 1,
        );
        await tester.pump(_frame);
        expect(shown(tester), isFalse);
        if (painter(tester) case final PickerPainter p) expect(p.reveal, 0);
        if (cats) expect(places(tester), isEmpty);
        await next.up();
      });

      for (final on in [true, false]) {
        testWidgets('turned ${on ? 'on' : 'off'} during a round, '
            'cats: $cats', (tester) async {
          removeAnimations(tester, on: !on);
          final felt = vibrations(tester);
          await openPicker(tester);
          if (cats) await tester.tap(find.byTooltip('Cat battle'));
          await tester.tap(find.byTooltip('Turn order'));
          await tester.pump();
          final a = await tester.startGesture(const Offset(100, 200));
          final b = await tester.startGesture(const Offset(300, 400));
          await tester.pump(const Duration(milliseconds: 2100));
          await tester.pump(_frame);
          expect(shown(tester), !on);
          felt.clear();
          removeAnimations(tester, on: on);
          await tester.pump();
          // On, the rest is skipped; off, the result stays.
          expect(shown(tester), isTrue);
          expect(readAloud(), ['Turn order picked']);
          await a.up();
          await b.up();
          final order = places(tester);
          final result = drawn<RoundPainter>(tester);
          await tester.pump(const Duration(milliseconds: 1300));
          if (on) expect(drawn<RoundPainter>(tester), result);
          final early = await tester.startGesture(const Offset(200, 500));
          await early.up();
          await tester.pump();
          expect(places(tester), order, reason: 'still time to read it');
          expect(felt, isEmpty);
          for (var i = 0; i < 80; i++) {
            await tester.pump(_frame);
          }
          expect(shown(tester), isTrue);
          expect(places(tester).values, unorderedEquals([1, 2]));
          expect(find.text('Touch the screen for a new round'), findsOneWidget);
        });
      }
    }
  });

  testWidgets('has readable text, and buttons easy to tap', (tester) async {
    Future<void> check(String screen) async {
      await expectAccessible(tester, screen);
      // The hint lets touches through, and the check above skips such text.
      expect(find.byType(Text), findsOneWidget);
      await expectLater(
        tester,
        meetsGuideline(
          CustomMinimumContrastGuideline(finder: find.byType(Text)),
        ),
        reason: screen,
      );
    }

    await openPicker(tester);
    await check('empty');
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    await tester.pump();
    await check('one finger');
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 2100));
    await a.up();
    await b.up();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Touch the screen for a new round'), findsOneWidget);
    await check('picked');
    await tester.tap(find.byTooltip('Cat battle'));
    await tester.pump(const Duration(seconds: 1));
    await check('cat battle');
  });

  for (final cats in [false, true]) {
    for (final order in [false, true]) {
      testWidgets('the hint covers nothing of the result, '
          'cats: $cats, order: $order', (tester) async {
        tester.view.physicalSize = const Size(415, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // Across the table: the first player is at either end.
        const top = Offset(200, 130);
        const bottom = Offset(210, 780);
        final winners = <Offset>{};
        for (var seed = 0; seed < 6; seed++) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            localized(FirstPlayerPage(random: Random(seed))),
          );
          if (cats) await tester.tap(find.byTooltip('Cat battle'));
          if (order) await tester.tap(find.byTooltip('Turn order'));
          await tester.pump();
          final a = await tester.startGesture(top, pointer: 1);
          final b = await tester.startGesture(bottom, pointer: 2);
          await tester.pump(const Duration(milliseconds: 2100));
          await a.up();
          await b.up();
          await tester.pump();
          final hint = find.text('Touch the screen for a new round');
          for (var i = 0; i < 200 && hint.evaluate().isEmpty; i++) {
            await tester.pump(_frame);
          }
          final painter = tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((w) => w.painter)
              .whereType<RoundPainter>()
              .single;
          winners.add(switch (painter) {
            final CatPainter p =>
              p.fingers.firstWhere((f) => f.id == p.battle!.winner).position,
            final PickerPainter p => p.winner!.position,
            _ => fail('unknown painter'),
          });
          final areas = painter.resultAreas(const Size(415, 900));
          expect(areas, isNotEmpty);
          final text = tester.getRect(hint);
          for (final area in areas) {
            expect(text.overlaps(area), isFalse, reason: 'seed $seed: $area');
          }
        }
        expect(winners, {top, bottom});
      });
    }
  }

  testWidgets('speaks French', (tester) async {
    await tester.pumpWidget(
      localized(
        FirstPlayerPage(random: Random(42)),
        locale: const Locale('fr'),
      ),
    );
    expect(
      find.text('Chaque joueur pose un doigt sur l’écran'),
      findsOneWidget,
    );
    expect(find.byTooltip('Combat de chats'), findsOneWidget);
    expect(find.byTooltip('Retour'), findsOneWidget);

    final a = await tester.startGesture(const Offset(100, 100), pointer: 1);
    await tester.pump();
    expect(find.bySemanticsLabel('1 joueur'), findsOneWidget);
    expect(find.text('En attente d’autres joueurs…'), findsOneWidget);
    final b = await tester.startGesture(const Offset(300, 300), pointer: 2);
    await tester.pump();
    expect(find.bySemanticsLabel('2 joueurs, tirage imminent'), findsOneWidget);
    await a.up();
    await b.up();
  });
}

const _frame = Duration(milliseconds: 100);
