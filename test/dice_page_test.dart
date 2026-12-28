import 'dart:math';

import 'dart:ui' show SemanticsAction;

import 'package:boardgame_companion/shared/arcane_tray.dart';
import 'package:boardgame_companion/features/dice/dice_page.dart';
import 'package:boardgame_companion/features/dice/die_face.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:boardgame_companion/shared/store.dart';

import 'helpers.dart';

void main() {
  Future<void> openDice(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(DicePage(random: Random(42))));
  }

  Future<void> roll(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  int valueOf(String label) =>
      int.parse(RegExp(r': (\d+)').firstMatch(label)!.group(1)!);

  Iterable<String> dieLabels(WidgetTester tester) => tester
      .widgetList<Semantics>(find.byType(Semantics))
      .map((s) => s.properties.label)
      .whereType<String>()
      .where((l) => l.startsWith('Die '));

  testWidgets('a phone on its side shows the dice beside the settings', (
    tester,
  ) async {
    // A Pixel 8 held sideways.
    tester.view.physicalSize = const Size(2400, 1080);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(DicePage(random: Random(42))));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('More dice'));
      await tester.pump();
    }
    await roll(tester);

    final tray = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ArcaneTrayPainter,
      ),
    );
    // The buttons sit to the left of the tray, which gets the height.
    expect(
      tester.getRect(find.byIcon(Icons.casino)).right,
      lessThan(tray.left),
    );
    expect(tray.height, greaterThan(300));
    // All six dice are in sight, and can be kept.
    expect(dieLabels(tester), hasLength(6));
    // The six rolled dice come first; a small one follows in the key.
    final dice = find.byType(DieFace);
    for (var i = 0; i < 6; i++) {
      expect(tray.contains(tester.getRect(dice.at(i)).bottomCenter), isTrue);
    }
    await tester.tap(dice.at(5));
    await tester.pump();
    expect(dieLabels(tester).where((l) => l.endsWith('kept')), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rolls two six-sided dice and shows their total', (tester) async {
    await openDice(tester);
    expect(find.text('2 dice'), findsOneWidget);
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);

    await roll(tester);
    final labels = dieLabels(tester).toList();
    expect(labels, hasLength(2));
    final values = [for (final l in labels) valueOf(l)];
    expect(find.bySemanticsLabel('Total ${values[0] + values[1]}'), findsOne);
    expect(find.text('Roll again'), findsOneWidget);
    // Two dice: no count per face yet.
    expect(find.text('BY VALUE'), findsNothing);
  });

  testWidgets('keeps a tapped die and rerolls the others', (tester) async {
    await openDice(tester);
    await tester.tap(find.byTooltip('More dice'));
    await tester.pump();
    expect(find.text('3 dice'), findsOneWidget);
    await roll(tester);
    expect(find.text('BY VALUE'), findsOneWidget);

    final first = dieLabels(tester).first;
    await tester.tap(find.bySemanticsLabel(first));
    await tester.pump();
    expect(find.bySemanticsLabel('$first, kept'), findsOneWidget);
    expect(find.text('Reroll 2 dice'), findsOneWidget);

    for (var i = 0; i < 5; i++) {
      await roll(tester);
      expect(dieLabels(tester).first, '$first, kept');
    }

    // Keep the others too: nothing left to roll.
    for (final label in dieLabels(tester).skip(1).toList()) {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pump();
    }
    expect(find.text('All dice held'), findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('All dice held'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(button.onPressed, isNull);

    // Release one: one die to reroll.
    await tester.tap(find.bySemanticsLabel(dieLabels(tester).last));
    await tester.pump();
    expect(find.text('Reroll 1 die'), findsOneWidget);
  });

  testWidgets('changing the dice clears the last roll', (tester) async {
    await openDice(tester);
    await roll(tester);
    await tester.tap(find.text('d20'));
    await tester.pump();
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);

    await roll(tester);
    for (final label in dieLabels(tester)) {
      expect(valueOf(label), inInclusiveRange(1, 20));
    }
  });

  testWidgets('comes back with the dice last chosen', (tester) async {
    final store = MemoryStore();
    Future<void> visit() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        localized(DicePage(random: Random(42)), store: store),
      );
    }

    ChoiceChip chip(String label) =>
        tester.widget(find.widgetWithText(ChoiceChip, label));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await visit();
    await tester.tap(find.byTooltip('More dice'));
    await tester.pump();
    await tester.tap(find.text('d20'));
    await tester.pump();

    await visit();
    expect(find.text('3 dice'), findsOneWidget);
    expect(chip('d20').selected, isTrue);
    await roll(tester);
    expect(dieLabels(tester), hasLength(3));

    // Unreadable: the usual dice.
    await store.write(DicePage.diceKey, '99d7');
    await visit();
    expect(find.text('2 dice'), findsOneWidget);
    expect(chip('d6').selected, isTrue);
  });

  testWidgets('a single die is shown alone, without total or holding', (
    tester,
  ) async {
    await openDice(tester);
    await tester.tap(find.byTooltip('Fewer dice'));
    await tester.pump();
    expect(find.text('1 die'), findsOneWidget);
    final fewer = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.remove),
    );
    expect(fewer.onPressed, isNull);

    await roll(tester);
    final label = dieLabels(tester).single;
    expect(find.textContaining('Total'), findsNothing);
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    expect(dieLabels(tester).single, label);
    expect(find.text('Roll again'), findsOneWidget);
  });

  testWidgets('goes up to twenty dice of a hundred sides', (tester) async {
    await openDice(tester);
    await tester.tap(find.text('d100'));
    for (var i = 0; i < 25; i++) {
      await tester.tap(find.byTooltip('More dice'), warnIfMissed: false);
      await tester.pump();
    }
    expect(find.text('20 dice'), findsOneWidget);
    await roll(tester);
    expect(dieLabels(tester), hasLength(20));
  });

  testWidgets('tumbles, then shows the total once the dice land', (
    tester,
  ) async {
    await openDice(tester);
    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('Rolling'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Rolling'), findsNothing);
    expect(find.text('?'), findsNothing);
  });

  testWidgets('screen readers read the result as the dice land', (
    tester,
  ) async {
    await openDice(tester);
    expect(readAloud(), isEmpty);
    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(readAloud(), ['Rolling']);
    await tester.pump(const Duration(seconds: 1));
    final total = dieLabels(tester).map(valueOf).reduce((a, b) => a + b);
    expect(readAloud(), ['Total $total']);

    // A single die has no total.
    await tester.tap(find.byTooltip('Fewer dice'));
    await tester.pump();
    expect(readAloud(), isEmpty);
    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(readAloud(), ['Die 1: rolling']);
    await tester.pump(const Duration(seconds: 1));
    expect(readAloud(), [dieLabels(tester).single]);
  });

  testWidgets('explains gold and red when a critical is rolled', (
    tester,
  ) async {
    await openDice(tester);
    await tester.tap(find.text('d4'));
    for (var i = 0; i < 18; i++) {
      await tester.tap(find.byTooltip('More dice'));
      await tester.pump();
    }
    await roll(tester);

    final labels = dieLabels(tester).toList();
    for (final label in labels) {
      final value = valueOf(label);
      expect(label.contains('critical success'), value == 4, reason: label);
      expect(label.contains('critical fail'), value == 1, reason: label);
    }
    // Twenty d4: both show up with this seed.
    expect(find.text('Critical success'), findsOneWidget);
    expect(find.text('Critical fail'), findsOneWidget);

    // The criticals that just landed pop or shudder, then settle.
    Iterable<Transform> scaled() => tester
        .widgetList<Transform>(find.byType(Transform))
        .where((t) => t.transform.getMaxScaleOnAxis() > 1.01);
    await tester.pump(const Duration(milliseconds: 300));
    expect(scaled(), isNotEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(scaled(), isEmpty);
  });

  testWidgets('no key without a critical', (tester) async {
    await openDice(tester);
    await tester.tap(find.text('d100'));
    await tester.pump();
    await roll(tester);
    for (final label in dieLabels(tester)) {
      expect(valueOf(label), inInclusiveRange(2, 99));
    }
    expect(find.text('Critical success'), findsNothing);
    expect(find.text('Critical fail'), findsNothing);
  });

  testWidgets('explains itself in a short guide', (tester) async {
    await openDice(tester);
    await tester.tap(find.byTooltip('How it works'));
    await tester.pumpAndSettle();
    expect(
      find.text('Gold: the highest face, a critical success.'),
      findsOneWidget,
    );
    expect(find.text('Red: a 1, a critical fail.'), findsOneWidget);

    expect(
      find.text('Reset starts a new turn: the roll count goes back to zero.'),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Red: a 1, a critical fail.'), findsNothing);
  });

  testWidgets('has readable text, and buttons easy to tap', (tester) async {
    await openDice(tester);
    await expectAccessible(tester, 'before a roll');
    await tester.tap(find.text('d4'));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('More dice'));
      await tester.pump();
    }
    await roll(tester);
    await tester.pumpAndSettle();
    // Everything a roll can show, down to the count per face.
    expect(find.text('Critical success'), findsOneWidget);
    expect(find.text('Critical fail'), findsOneWidget);
    await expectAccessible(tester, 'rolled');
    await tester.ensureVisible(find.text('BY VALUE'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'count per face');
    await tester.tap(find.byTooltip('How it works'));
    await tester.pumpAndSettle();
    await expectAccessible(tester, 'help');
  });

  testWidgets('counts rolls and resets for a new turn', (tester) async {
    await openDice(tester);
    IconButton reset() => tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.restart_alt),
    );
    expect(reset().onPressed, isNull);

    await roll(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(dieLabels(tester).first));
    await tester.pump();
    await roll(tester);
    expect(find.text('Roll 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Reset'));
    await tester.pump();
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
    expect(find.text('Roll'), findsOneWidget);
    expect(find.text('2 dice'), findsOneWidget);
    expect(reset().onPressed, isNull);

    await roll(tester);
    expect(find.text('Roll 1'), findsOneWidget);
    expect(dieLabels(tester).where((l) => l.endsWith('kept')), isEmpty);
  });

  testWidgets('reset during a roll stops the dice', (tester) async {
    await openDice(tester);
    await tester.tap(find.byIcon(Icons.casino));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byTooltip('Reset'));
    await tester.pump();
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
    // The stopped roll does not come back when its time is up.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
    expect(find.text('Roll'), findsOneWidget);
  });

  testWidgets('tapping the dice already chosen keeps the roll', (tester) async {
    await openDice(tester);
    await roll(tester);
    final first = dieLabels(tester).first;
    await tester.tap(find.bySemanticsLabel(first));
    await tester.pump();
    final before = dieLabels(tester).toList();

    await tester.tap(find.text('d6'));
    await tester.pump();
    expect(dieLabels(tester), before);
    expect(before.first, '$first, kept');
    expect(find.text('Roll 1'), findsOneWidget);
  });

  testWidgets('screen readers can keep and release dice', (tester) async {
    final semantics = tester.ensureSemantics();
    await openDice(tester);
    await roll(tester);
    final first = dieLabels(tester).first;

    tester.semantics.tap(find.semantics.byLabel(first));
    await tester.pump();
    expect(dieLabels(tester).first, '$first, kept');

    tester.semantics.tap(find.semantics.byLabel('$first, kept'));
    await tester.pump();
    expect(dieLabels(tester).first, first);

    // A single die cannot be kept: no button, no tap action.
    await tester.tap(find.byTooltip('Fewer dice'));
    await tester.pump();
    await roll(tester);
    final only = tester.getSemantics(
      find.bySemanticsLabel(dieLabels(tester).single),
    );
    expect(only.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(only.flagsCollection.isButton, isFalse);
    semantics.dispose();
  });

  group('changing the dice during a roll stops it', () {
    for (final (name, change) in [
      ('more dice', (WidgetTester t) => t.tap(find.byTooltip('More dice'))),
      ('other sides', (WidgetTester t) => t.tap(find.text('d20'))),
    ]) {
      testWidgets(name, (tester) async {
        await openDice(tester);
        await tester.tap(find.byIcon(Icons.casino));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await change(tester);
        await tester.pump();
        // Past the end of the stopped roll: nothing comes back, nothing throws.
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        expect(find.text('Choose your dice, then tap Roll'), findsOneWidget);
        expect(find.text('Roll'), findsOneWidget);

        await roll(tester);
        expect(find.text('Roll 1'), findsOneWidget);
      });
    }
  });

  testWidgets('speaks French', (tester) async {
    await tester.pumpWidget(
      localized(DicePage(random: Random(42)), locale: const Locale('fr')),
    );
    expect(find.text('2 dés'), findsOneWidget);
    await tester.tap(find.text('Lancer'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Lancer 1'), findsOneWidget);
    expect(find.text('Relancer'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Dé 1\u00A0: \d+')), findsOneWidget);
  });

  for (final (size, locale, success, kept) in [
    // A split-screen window: wider than tall once the bars are in.
    (const Size(360, 400), const Locale('en'), 'Critical success', 'kept'),
    // A small phone on its side, with the longer French key.
    (const Size(480, 320), const Locale('fr'), 'Réussite critique', 'gardé'),
  ]) {
    testWidgets('a small window keeps dice reachable ($size)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        localized(DicePage(random: _Highest()), locale: locale),
      );
      final more = find.byIcon(Icons.add);
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pump();
      await tester.ensureVisible(find.byIcon(Icons.casino));
      await tester.pumpAndSettle();
      await roll(tester);
      expect(tester.takeException(), isNull);

      final die = find.byType(DieFace).first;
      await tester.ensureVisible(die);
      await tester.pumpAndSettle();
      // A die is wide enough to see and to tap.
      expect(tester.getSize(die).width, greaterThanOrEqualTo(48));
      await tester.tap(die);
      await tester.pump();
      final labels = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .map((s) => s.properties.label ?? '');
      expect(labels.where((l) => l.endsWith(', $kept')), hasLength(1));
      await tester.ensureVisible(find.text(success));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}

/// Always the highest side: every die a critical success.
class _Highest implements Random {
  @override
  int nextInt(int max) => max - 1;

  @override
  double nextDouble() => 0.5;

  @override
  bool nextBool() => true;
}
