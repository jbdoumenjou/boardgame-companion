import 'score_game.dart';

/// Games whose scoring is known, to fill in the settings of a quest. Their
/// names are in `Strings.gameName`. A quest is saved with the enum's name:
/// renaming one here makes its saved quest open as any game.
enum KnownGame {
  sixNimmt(goal: Goal.lowest, target: 66, fullRounds: true),
  skyjo(goal: Goal.lowest, target: 100, fullRounds: true);

  const KnownGame({required this.goal, this.target, this.fullRounds = false});

  final Goal goal;
  final int? target;

  /// Whether points are counted for everyone as a round ends. The round in
  /// which a player reaches the target is then played to its end, rather
  /// than the game ending at once.
  final bool fullRounds;
}
