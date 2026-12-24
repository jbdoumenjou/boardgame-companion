import 'dart:math';

export '../../shared/cat_art.dart' show CatHero;

/// An attack. What the attacker shouts is in `Strings.shout`.
enum CatPower { fireball, lightning, frost, sword, fish, yarn }

class Attack {
  const Attack({
    required this.attacker,
    required this.target,
    required this.power,
    required this.knockOut,
    this.duel = false,
  });

  final int attacker;
  final int target;
  final CatPower power;

  /// False when the target dodges.
  final bool knockOut;

  /// Between the last two cats standing: both cast at once, so that
  /// nobody can tell the attacker, the likely winner, before the outcome.
  final bool duel;
}

/// A scripted fight between cats, identified by finger id.
///
/// The [winner] is picked beforehand, so the battle never changes anyone's
/// odds. It keeps the secret until the end: any standing cat may attack,
/// and any may dodge, at most [maxDodges] times in all; only the winner is
/// never knocked out.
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
      // A miss now and then, on any standing cat: a miss on the winner
      // alone would give it away.
      final miss = dodges < maxDodges && random.nextInt(standing.length) == 0;
      final targets = miss
          ? standing
          : [
              for (final c in standing)
                if (c != winner) c,
            ];
      final target = targets[random.nextInt(targets.length)];
      final duel = standing.length == 2;
      final attackers = [
        for (final c in standing)
          if (c != target) c,
      ];
      if (miss) {
        dodges++;
      } else {
        standing.remove(target);
        _knockOutSteps[target] = attacks.length;
      }
      attacks.add(
        Attack(
          attacker: attackers[random.nextInt(attackers.length)],
          target: target,
          power: CatPower.values[random.nextInt(CatPower.values.length)],
          knockOut: !miss,
          duel: duel,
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
