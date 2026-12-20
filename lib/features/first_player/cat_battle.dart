import 'dart:math';

/// The headgear of a cat warrior; purely cosmetic.
enum CatHero { knight, wizard, viking, ranger }

/// An attack, with what the attacker shouts while casting it.
enum CatPower {
  fireball('Fireball!'),
  lightning('Thunder paw!'),
  frost('Frost breath!'),
  sword('Sword slash!'),
  fish('Fish slap!'),
  yarn('Yarn of doom!');

  const CatPower(this.shout);

  final String shout;
}

class Attack {
  const Attack({
    required this.attacker,
    required this.target,
    required this.power,
    required this.knockOut,
  });

  final int attacker;
  final int target;
  final CatPower power;

  /// False when the target dodges.
  final bool knockOut;
}

/// A scripted fight between cats, identified by finger id.
///
/// The [winner] is picked beforehand, so the battle never changes anyone's
/// odds: it attacks at random, but only the winner dodges, at most
/// [maxDodges] times, and every other cat is knocked out once.
class CatBattle {
  CatBattle({
    required List<int> cats,
    required this.winner,
    required Random random,
    int maxDodges = 2,
  }) {
    if (cats.length < 2 || !cats.contains(winner)) {
      throw ArgumentError('needs the winner and at least one other cat');
    }
    final standing = [...cats];
    var dodges = 0;
    while (standing.length > 1) {
      final targets = dodges < maxDodges
          ? standing
          : [
              for (final c in standing)
                if (c != winner) c,
            ];
      final target = targets[random.nextInt(targets.length)];
      final attackers = [
        for (final c in standing)
          if (c != target) c,
      ];
      final knockOut = target != winner;
      if (knockOut) {
        standing.remove(target);
        _knockOutSteps[target] = attacks.length;
      } else {
        dodges++;
      }
      attacks.add(
        Attack(
          attacker: attackers[random.nextInt(attackers.length)],
          target: target,
          power: CatPower.values[random.nextInt(CatPower.values.length)],
          knockOut: knockOut,
        ),
      );
    }
  }

  static const stepDuration = Duration(milliseconds: 900);
  static const victoryDuration = Duration(milliseconds: 1500);

  /// Fraction of a step at which its attack lands.
  static const impactAt = 0.6;

  final int winner;
  final attacks = <Attack>[];
  final _knockOutSteps = <int, int>{};

  Duration get duration => stepDuration * attacks.length + victoryDuration;

  /// The index of the attack that knocks [cat] out; null for the winner.
  int? knockOutStep(int cat) => _knockOutSteps[cat];

  /// Number of attacks that have landed [elapsed] after the start.
  int hitsAt(Duration elapsed) {
    final steps = elapsed.inMicroseconds / stepDuration.inMicroseconds;
    return (steps + 1 - impactAt).floor().clamp(0, attacks.length);
  }
}
