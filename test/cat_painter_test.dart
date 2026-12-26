import 'dart:math';
import 'dart:ui';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/cat_painter.dart';
import 'package:boardgame_companion/features/first_player/picker_round.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardgame_companion/l10n/strings.dart';

void main() {
  // Pixels are checked by eye on a device; this makes sure that every hat,
  // power and phase of the battle paints without error.
  testWidgets('paints every hat, power and phase', (tester) async {
    final fingers = [
      for (final hero in CatHero.values)
        Finger(
          id: hero.index,
          position: Offset(100.0 + 50 * hero.index, 200.0 * hero.index),
          color: fingerPalette[hero.index],
          effect: FingerEffect.pulse,
          hero: hero,
        ),
    ];
    final ids = [for (final f in fingers) f.id];
    void paint(CatBattle? battle, Duration at) {
      CatPainter(
        fingers: fingers,
        battle: battle,
        time: 1.5,
        countdownProgress: battle == null ? 0.5 : null,
        battleTime: at,
        strings: const EnglishStrings(),
      ).paint(Canvas(PictureRecorder()), const Size(400, 800));
    }

    paint(null, Duration.zero);
    final seen = <CatPower>{};
    for (var seed = 0; seen.length < CatPower.values.length; seed++) {
      final battle = CatBattle(cats: ids, winner: 0, random: Random(seed));
      seen.addAll(battle.attacks.map((a) => a.power));
      for (var ms = 0; ms <= battle.duration.inMilliseconds; ms += 50) {
        paint(battle, Duration(milliseconds: ms));
      }
    }
  });

  test('shows the turn order once the battle is over, not before', () {
    final fingers = [
      for (final (i, position) in const [
        Offset(80, 700),
        Offset(320, 700),
        Offset(80, 100),
        Offset(320, 100),
      ].indexed)
        Finger(
          id: i,
          position: position,
          color: fingerPalette[i],
          effect: FingerEffect.pulse,
          hero: CatHero.values[i],
        ),
    ];
    final battle = CatBattle(cats: [0, 1, 2, 3], winner: 2, random: Random(0));
    CatPainter at(Duration time, {bool showOrder = true}) => CatPainter(
      fingers: fingers,
      battle: battle,
      time: 1.5,
      countdownProgress: null,
      battleTime: time,
      showOrder: showOrder,
      strings: const EnglishStrings(),
    );
    void Function(Canvas) paint(Duration time) =>
        (canvas) => at(time).paint(canvas, const Size(400, 800));

    final end = CatBattle.stepDuration * battle.attacks.length;
    const tick = Duration(milliseconds: 10);
    for (var t = Duration.zero; t <= end; t += tick) {
      expect(at(t).places, isEmpty, reason: '$t');
    }
    expect(at(battle.duration, showOrder: false).places, isEmpty);
    for (final t in [end + tick, battle.duration]) {
      final places = at(t).places;
      expect(places.values, unorderedEquals([1, 2, 3, 4]));
      expect(places[2], 1, reason: 'the winner plays first');
      for (final a in battle.attacks.where((a) => a.knockOut)) {
        expect(places[a.target], battle.placeOf(a.target));
      }
      // "Victory!" and a number for each finger.
      expect(paint(t), paintsExactlyCountTimes(#drawParagraph, 5));
    }
  });

  test('each place faces its player, even with fingers side by side', () {
    const size = Size(420, 840);
    final fingers = [
      for (final (i, position) in const [
        Offset(35, 780),
        Offset(105, 780),
        Offset(175, 780),
        Offset(245, 780),
        Offset(315, 780),
        Offset(385, 780),
        // The very middle has no side: read from the bottom.
        Offset(210, 420),
      ].indexed)
        Finger(
          id: i,
          position: position,
          color: fingerPalette[i],
          effect: FingerEffect.pulse,
          hero: CatHero.values[i % CatHero.values.length],
        ),
    ];
    final battle = CatBattle(
      cats: [for (final f in fingers) f.id],
      winner: 2,
      random: Random(0),
    );
    final canvas = TestRecordingCanvas();
    CatPainter(
      fingers: fingers,
      battle: battle,
      time: 1.5,
      countdownProgress: null,
      battleTime: battle.duration,
      showOrder: true,
      strings: const EnglishStrings(),
    ).paint(canvas, size);

    // The numbers come last, each moved to its finger, then turned.
    final calls = [for (final call in canvas.invocations) call.invocation];
    final turns = [
      for (final (i, call) in calls.indexed)
        if (call.memberName == #drawParagraph)
          calls[i - 1].positionalArguments.single as double,
    ];
    final angles = turns.sublist(turns.length - fingers.length);
    for (final (i, f) in fingers.indexed) {
      final fromCenter = f.position - size.center(Offset.zero);
      final facing = i == 6 ? 0.0 : fromCenter.direction - pi / 2;
      expect(angles[i], closeTo(facing, 1e-9), reason: 'finger $i');
    }
  });

  testWidgets('in a duel, nothing shows who attacks before the outcome', (
    tester,
  ) async {
    final fingers = [
      for (final (i, position) in const [
        Offset(200, 700),
        Offset(200, 100),
      ].indexed)
        Finger(
          id: i,
          position: position,
          color: fingerPalette[i],
          effect: FingerEffect.pulse,
          hero: CatHero.values[i],
        ),
    ];
    final battle = CatBattle(cats: [0, 1], winner: 0, random: Random(0));
    const step = CatBattle.stepDuration;

    /// The first step at [t] of it, with cat [attacker] attacking.
    Future<List<int>> frame(
      int attacker, {
      required bool knockOut,
      required double t,
      bool duel = true,
      CatPower power = CatPower.sword,
    }) async {
      battle.attacks[0] = Attack(
        attacker: attacker,
        target: 1 - attacker,
        power: power,
        knockOut: knockOut,
        duel: duel,
      );
      final recorder = PictureRecorder();
      CatPainter(
        fingers: fingers,
        battle: battle,
        time: 1.5,
        countdownProgress: null,
        battleTime: step * t,
        strings: const EnglishStrings(),
      ).paint(Canvas(recorder), const Size(400, 800));
      final bytes = await tester.runAsync(() async {
        final image = await recorder.endRecording().toImage(400, 800);
        return image.toByteData();
      });
      return bytes!.buffer.asUint8List();
    }

    // Until the impact for a knock-out, and until the target starts to
    // jump aside for a miss.
    for (final (knockOut, times) in const [
      (true, [0.1, 0.3, 0.55]),
      (false, [0.1, 0.3, 0.44]),
    ]) {
      for (final t in times) {
        expect(
          await frame(0, knockOut: knockOut, t: t),
          await frame(1, knockOut: knockOut, t: t),
          reason: 'knockOut: $knockOut, t: $t',
        );
      }
    }
    // Spells cross on their way, whoever casts.
    for (final t in const [0.3, 0.5]) {
      expect(
        await frame(0, knockOut: true, t: t, power: CatPower.fireball),
        await frame(1, knockOut: true, t: t, power: CatPower.fireball),
        reason: 'fireball, t: $t',
      );
    }
    // Outside a duel, the attacker shows: the check above can tell.
    expect(
      await frame(0, knockOut: true, t: 0.3, duel: false),
      isNot(await frame(1, knockOut: true, t: 0.3, duel: false)),
    );
  });

  test('in a sword duel, the cats move smoothly through the outcome', () {
    final fingers = [
      for (final (i, position) in const [
        Offset(200, 700),
        Offset(200, 100),
      ].indexed)
        Finger(
          id: i,
          position: position,
          color: fingerPalette[i],
          effect: FingerEffect.pulse,
          hero: CatHero.values[i],
        ),
    ];
    const size = Size(400, 800);
    const step = CatBattle.stepDuration;
    const hit = CatBattle.impactAt;
    const jump = hit - 0.15;
    Map<int, Offset> at(CatBattle battle, double t) => CatPainter(
      fingers: fingers,
      battle: battle,
      time: 1.5,
      countdownProgress: null,
      battleTime: step * t,
      strings: const EnglishStrings(),
    ).positions(size);

    for (final knockOut in [true, false]) {
      // A two-cat battle that opens with this outcome, fought with swords.
      var seed = 0;
      var battle = CatBattle(cats: [0, 1], winner: 0, random: Random(seed));
      while (battle.attacks.first.knockOut != knockOut) {
        battle = CatBattle(cats: [0, 1], winner: 0, random: Random(++seed));
      }
      final first = battle.attacks.first;
      battle.attacks[0] = Attack(
        attacker: first.attacker,
        target: first.target,
        power: CatPower.sword,
        knockOut: knockOut,
        duel: true,
      );
      final start = at(battle, 0);
      for (final t in [jump, hit]) {
        final before = at(battle, t - 0.001);
        final after = at(battle, t + 0.001);
        for (final cat in [0, 1]) {
          expect(
            (after[cat]! - before[cat]!).distance,
            lessThan(2),
            reason: 'knockOut: $knockOut, cat $cat at $t',
          );
        }
      }
      // The blow lands where the swords meet, far from where cats stood.
      final blow = at(battle, hit + 0.001);
      expect(
        (blow[first.target]! - start[first.target]!).distance,
        greaterThan(50),
      );
      expect((blow[0]! - blow[1]!).distance, lessThan(80));
    }
  });

  group('placeCats', () {
    const screen = Size(400, 800);
    const middle = Offset(200, 400);

    test('puts each cat in the middle, on its side, facing its player', () {
      final cats = placeCats(const [
        Offset(200, 750),
        Offset(200, 50),
        Offset(20, 400),
      ], screen);
      final [bottom, top, left] = cats;
      expect(bottom.position.dy, greaterThan(400));
      expect(bottom.angle, closeTo(0, 1e-9));
      expect(top.position.dy, lessThan(400));
      expect(top.angle.abs(), closeTo(pi, 1e-9));
      expect(left.position.dx, lessThan(200));
      expect(left.angle, closeTo(pi / 2, 1e-9));
      for (final c in cats) {
        expect((c.position - middle).distance, lessThan(150));
      }
    });

    test('spreads cats summoned on the same side', () {
      final fingers = [
        for (var i = 0; i < 10; i++) Offset(150 + 10.0 * i, 780),
      ];
      final cats = placeCats(fingers, screen);
      for (var i = 0; i < cats.length; i++) {
        for (var j = i + 1; j < cats.length; j++) {
          final gap = (cats[i].position - cats[j].position).distance;
          expect(gap, greaterThan(60), reason: 'cats $i and $j overlap');
        }
      }
      // Left to right, as their fingers.
      expect(cats.first.position.dx, lessThan(cats.last.position.dx));
    });

    test('spreads cats evenly when the ring is crowded', () {
      // Found by search: pushing these apart would wrap around the ring.
      const sides = [0.14, 1.17, 1.37, 1.45, 1.46, 1.82, 2.89, 3.5, 4.04, 5.26];
      final fingers = [
        for (final a in sides) middle + Offset(cos(a), sin(a)) * 300,
      ];
      final cats = placeCats(fingers, screen);
      for (var i = 0; i < cats.length; i++) {
        for (var j = i + 1; j < cats.length; j++) {
          final gap = (cats[i].position - cats[j].position).distance;
          expect(gap, greaterThan(55), reason: 'cats $i and $j overlap');
        }
      }
    });

    test('a lone finger in the very middle gets a cat below it', () {
      final [cat] = placeCats(const [middle], screen);
      expect(cat.position.dy, greaterThan(400));
      expect(cat.angle, 0);
    });
  });
}
