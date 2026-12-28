import 'dart:math';

import 'package:boardgame_companion/features/dice/dice_cup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rolls every face of the chosen dice, and only those', () {
    for (final sides in DiceCup.sidesOptions) {
      final cup = DiceCup(random: Random(sides), count: 5, sides: sides);
      final seen = <int>{};
      for (var i = 0; i < 100 * sides; i++) {
        cup.roll();
        expect(cup.values, hasLength(5));
        seen.addAll(cup.values);
      }
      expect(seen, {for (var f = 1; f <= sides; f++) f}, reason: 'd$sides');
    }
  });

  test('adds the dice up', () {
    final cup = DiceCup(random: Random(0), count: 3)..roll();
    expect(cup.total, cup.values.reduce((a, b) => a + b));
  });

  test('keeps held dice and rerolls the others', () {
    final cup = DiceCup(random: Random(1), count: 5)..roll();
    cup
      ..toggleHold(0)
      ..toggleHold(3);
    final kept = [cup.values[0], cup.values[3]];
    expect(cup.rollingCount, 3);

    for (var i = 0; i < 20; i++) {
      expect(cup.roll(), [1, 2, 4]);
      expect([cup.values[0], cup.values[3]], kept);
    }

    cup.toggleHold(0);
    expect(cup.isHeld(0), isFalse);
    expect(cup.rollingCount, 4);
  });

  test('rolls nothing when every die is held', () {
    final cup = DiceCup(random: Random(2))..roll();
    final before = cup.values;
    cup
      ..toggleHold(0)
      ..toggleHold(1);
    expect(cup.rollingCount, 0);
    expect(cup.roll(), isEmpty);
    expect(cup.values, before);
  });

  test('changing the dice starts over', () {
    final cup = DiceCup(random: Random(3))..roll();
    cup.toggleHold(0);
    cup.count = 4;
    expect(cup.hasRolled, isFalse);
    expect(cup.rollingCount, 4);

    cup
      ..roll()
      ..toggleHold(1);
    cup.sides = 20;
    expect(cup.hasRolled, isFalse);
    expect(cup.isHeld(1), isFalse);
  });

  test('refuses impossible dice', () {
    final cup = DiceCup(random: Random(4));
    expect(() => cup.count = 0, throwsRangeError);
    expect(() => cup.count = DiceCup.maxCount + 1, throwsRangeError);
    expect(() => cup.sides = 7, throwsArgumentError);
    expect(() => cup.toggleHold(0), throwsStateError);
    cup.roll();
    expect(() => cup.toggleHold(2), throwsRangeError);
  });

  test('counts each face, highest first', () {
    final cup = DiceCup(random: Random(5), count: 20)..roll();
    final byFace = cup.byFace;
    expect(byFace.map((e) => e.face), [
      for (final f in cup.values.toSet().toList()..sort((a, b) => b - a)) f,
    ]);
    for (final (:face, :count) in byFace) {
      expect(count, cup.values.where((v) => v == face).length);
    }
  });

  test('counts rolls until a reset', () {
    final cup = DiceCup(random: Random(6));
    expect(cup.rolls, 0);
    cup
      ..roll()
      ..roll()
      ..toggleHold(0)
      ..roll();
    expect(cup.rolls, 3);

    // Nothing left to roll: no roll counted.
    cup
      ..toggleHold(1)
      ..roll();
    expect(cup.rolls, 3);

    cup.reset();
    expect(cup.rolls, 0);
    expect(cup.hasRolled, isFalse);
    expect(cup.isHeld(0), isFalse);
    expect((cup.count, cup.sides), (2, 6));

    cup
      ..roll()
      ..sides = 8;
    expect(cup.rolls, 0);
  });

  test('takes the dice of a notation, and nothing else', () {
    final cup = DiceCup(random: Random(6))..roll();
    expect(cup.notation, '2d6');

    // Too few, too many, no such die, no notation: the roll stays too.
    for (final text in [
      '',
      '0d6',
      '21d6',
      '3d7',
      '3d',
      'd6',
      '3d6 ',
      '9999d6',
    ]) {
      cup.take(text);
      expect(cup.notation, '2d6', reason: '"$text"');
      expect(cup.hasRolled, isTrue, reason: '"$text"');
    }

    cup.take('20d100');
    expect((cup.count, cup.sides), (20, 100));
    expect(cup.notation, '20d100');
    expect(cup.hasRolled, isFalse);
  });
}
