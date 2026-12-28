import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../features/first_player/cat_battle.dart';
import '../features/score/games.dart';
import '../features/score/score_game.dart';

/// Every text the app shows, in English and French. Plain Dart: the compiler
/// refuses a language that misses a text.
abstract class Strings {
  const Strings();

  static const supportedLocales = [Locale('en'), Locale('fr')];

  static const LocalizationsDelegate<Strings> delegate = _StringsDelegate();

  static Strings of(BuildContext context) =>
      Localizations.of<Strings>(context, Strings)!;

  static Strings forLocale(Locale locale) => switch (locale.languageCode) {
    'fr' => const FrenchStrings(),
    _ => const EnglishStrings(),
  };

  // Home
  String get language;
  String get firstPlayer;
  String get dice;
  String version(String version);
  String upToDate(String version);
  String updateTo(String version);
  String get sandTimer;
  String get musicOn;
  String get musicOff;
  String get start;
  String get pause;
  String get resume;
  String get again;
  String get timesUp;
  String get tapGlass;
  String timeLeft(String clock);

  // First player
  String get back;
  String get catBattle;
  String get turnOrder;
  String get newRoundHint;
  String get fingerHint;
  String get catHint;
  String get waitingHint;
  String get battleInProgress;
  String get firstPlayerPicked;
  String get turnOrderPicked;
  String players(int n);
  String playersPickingSoon(int n);
  String get victory;
  String get knockOut;
  String get miss;
  String shout(CatPower power);

  // Dice
  String diceCount(int n);
  String get roll;
  String get rollAgain;
  String get allDiceHeld;
  String reroll(int n);
  String get howItWorks;
  String get reset;
  String get fewerDice;
  String get moreDice;
  String get chooseDice;
  String get chooseDiceOrShake;
  String get allowShake;
  String get helpRoll;
  String get helpKeep;
  String get helpGold;
  String get helpRed;
  String get helpByValue;
  String get helpReset;
  String get helpShake;
  String get soundOn;
  String get soundOff;
  String get rolling;
  String totalOf(int total);
  String get total;
  String get byValue;
  String get tapToKeep;
  String get shakeAgain;
  String rollNumber(int n);
  String get criticalSuccess;
  String get criticalFail;
  String die(int number, int value, {String? critical, bool kept = false});
  String dieRolling(int number);

  // Scores
  String get scores;
  String get partyTitle;
  String get heroName;
  String get addHero;
  String removeHero(String name);
  String moveHero(String name);
  String get moveUp;
  String get moveDown;

  /// Its "≡" is drawn as the handle's icon.
  String get orderHint;
  String get dragHandle;
  String get pastHeroes;
  String get sameParty;
  String playAgain(String game);
  String get orNewQuest;
  String get game;
  String get anyGame;
  String get editGame;
  String get fewerSettings;
  String get editOrDeleteGame;

  /// How a known game is scored, in one line.
  String gameRules({
    required bool lowestWins,
    int? target,
    int? rounds,
    int categories = 0,
  }) => [
    lowestWins ? this.lowestWins : highestWins,
    if (target != null) endsAtScore(target),
    if (categories > 0)
      categoryCount(categories)
    else if (rounds != null)
      roundCount(rounds),
  ].join(' · ');
  String endsAtScore(int target);
  String roundCount(int n);
  String categoryCount(int n);
  String get ownGameName;
  String get ownGameHint;
  String get renameGame;
  String replacesGame(String name);
  String get roundAtOnce;
  String get saveGame;
  String get yourGame;
  String get yourGames;
  String get builtInGames;
  String get deleteGame;
  String gameDeleted(String name);
  String gameName(KnownGame game);
  String get highestWins;
  String get lowestWins;
  String get beginQuest;
  String get addPlayer;
  String get hallTitle;
  String get undo;
  String get endQuest;

  /// [endQuest] on a small button.
  String get end;
  String get newParty;
  String get leaveQuest;
  String get cancel;
  String points(int n);
  String changed(String name, int amount);
  String heroLabel(
    String name,
    int score,
    int rank, {
    required bool leader,
    int roundPoints = 0,
  });
  String thisRound(int points);
  String clearRound(String name);
  String changeSign(String name);
  String newHero(String name);
  String get forgetAHero;
  String forgotten(String name);
  String morePoint(String name, [int step = 1]);
  String lessPoint(String name, [int step = 1]);
  String editScore(String name);
  String get add;
  String get subtract;
  String get victoryTitle;
  String triumph(List<String> names);
  String get rematch;
  String get resumeQuest;
  String get endsAt;
  String get noLimit;
  String get anyAmountHint;
  String get undoLast;
  String toGo(int points);
  String round(int n);
  String roundInProgress(int n);
  String get nextRound;
  String get enterPoints;
  String get endRound;
  String roundEnded(int n);
  String get scoreSheet;
  String get sheetTotal;

  // A game scored by categories
  String categoryName(ScoreCategory category);

  /// How the points of [category] are counted.
  String categoryHint(ScoreCategory category);
  String continueWith(String category);
  String nextCategory(String category);
  String get seeSheet;
  String get correctHint;
  String stepOf(int n, int total);

  /// A row of the sheet for a screen reader: "Science, Léa 13, Tom 21".
  /// Without [points], it is still to be counted.
  String sheetRow(String name, List<(String hero, int points)> points) =>
      [name, for (final (hero, n) in points) '$hero $n'].join(', ');
  String get roundsLimit;
  String roundOf(int n, int total);
  String get lastRound;

  /// The game of a quest; null if it has no name.
  String? questGame(ScoreGame quest) => switch (quest.known) {
    null => quest.ownName,
    final known => gameName(known),
  };
  String get records;
  String get wins;
  String winsOutOf(int played);
  String heroWins(String name, int wins, int played);
  String nthWin(int n, String? game);
  String get pastQuests;
  String get noPastQuests;
  String get allGames;
  String get unnamedGame;
  String get deleteQuest;
  String get questDeleted;
  String get questNotKept;
  String get leaveAnyway;
}

/// "a, b and c", with [and] in the language.
String _list(List<String> names, String and) => names.length == 1
    ? names.single
    : '${names.sublist(0, names.length - 1).join(', ')} $and ${names.last}';

class EnglishStrings extends Strings {
  const EnglishStrings();

  @override
  String get language => 'Language';
  @override
  String get firstPlayer => 'First player';
  @override
  String get dice => 'Dice';
  @override
  String version(String version) => 'Version $version';
  @override
  String upToDate(String version) => 'Version $version · Up to date';
  @override
  String updateTo(String version) => 'New version $version · Update';
  @override
  String get sandTimer => 'Sand timer';
  @override
  String get musicOn => 'Turn the music on';
  @override
  String get musicOff => 'Turn the music off';
  @override
  String get start => 'Start';
  @override
  String get pause => 'Pause';
  @override
  String get resume => 'Resume';
  @override
  String get again => 'Again';
  @override
  String get timesUp => "Time's up!";
  @override
  String get tapGlass => 'Tap the hourglass to start or pause';
  @override
  String timeLeft(String clock) => 'Sand timer, $clock left';

  @override
  String get back => 'Back';
  @override
  String get catBattle => 'Cat battle';
  @override
  String get turnOrder => 'Turn order';
  @override
  String get newRoundHint => 'Touch the screen for a new round';
  @override
  String get fingerHint => 'Every player puts a finger on the screen';
  @override
  String get catHint =>
      'Every player puts a finger on the screen to summon a cat warrior';
  @override
  String get waitingHint => 'Waiting for more players…';
  @override
  String get battleInProgress => 'Cat battle in progress';
  @override
  String get firstPlayerPicked => 'First player picked';
  @override
  String get turnOrderPicked => 'Turn order picked';
  @override
  String players(int n) => n == 1 ? '1 player' : '$n players';
  @override
  String playersPickingSoon(int n) => '${players(n)}, picking soon';
  @override
  String get victory => 'Victory!';
  @override
  String get knockOut => 'KO!';
  @override
  String get miss => 'Miss!';
  @override
  String shout(CatPower power) => switch (power) {
    CatPower.fireball => 'Fireball!',
    CatPower.lightning => 'Thunder paw!',
    CatPower.frost => 'Frost breath!',
    CatPower.sword => 'Sword slash!',
    CatPower.fish => 'Fish slap!',
    CatPower.yarn => 'Yarn of doom!',
  };

  @override
  String diceCount(int n) => n == 1 ? '1 die' : '$n dice';
  @override
  String get roll => 'Roll';
  @override
  String get rollAgain => 'Roll again';
  @override
  String get allDiceHeld => 'All dice held';
  @override
  String reroll(int n) => 'Reroll ${diceCount(n)}';
  @override
  String get howItWorks => 'How it works';
  @override
  String get reset => 'Reset';
  @override
  String get fewerDice => 'Fewer dice';
  @override
  String get moreDice => 'More dice';
  @override
  String get chooseDice => 'Choose your dice, then tap Roll';
  @override
  String get chooseDiceOrShake =>
      'Choose your dice, then tap Roll or shake the phone';
  @override
  String get allowShake => 'Roll by shaking the phone';
  @override
  String get helpRoll => 'Choose how many dice and their sides, then tap Roll.';
  @override
  String get helpKeep =>
      'Tap a die to keep it: the next roll leaves it as it is.';
  @override
  String get helpGold => 'Gold: the highest face, a critical success.';
  @override
  String get helpRed => 'Red: a 1, a critical fail.';
  @override
  String get helpByValue => 'With 3 dice or more, By value counts each face.';
  @override
  String get helpReset =>
      'Reset starts a new turn: the roll count goes back to zero.';
  @override
  String get helpShake =>
      'Or shake the phone like a dice cup: the dice rattle, and land when '
      'you stop.';
  @override
  String get soundOn => 'Turn the sound on';
  @override
  String get soundOff => 'Turn the sound off';
  @override
  String get rolling => 'Rolling';
  @override
  String totalOf(int total) => 'Total $total';
  @override
  String get total => 'TOTAL';
  @override
  String get byValue => 'BY VALUE';
  @override
  String get tapToKeep => 'Tap a die to keep it for the next roll';
  @override
  String get shakeAgain => 'Shake the phone to roll again';
  @override
  String rollNumber(int n) => 'Roll $n';
  @override
  String get criticalSuccess => 'Critical success';
  @override
  String get criticalFail => 'Critical fail';
  @override
  String die(int number, int value, {String? critical, bool kept = false}) => [
    'Die $number: $value',
    if (critical != null) critical.toLowerCase(),
    if (kept) 'kept',
  ].join(', ');

  @override
  String dieRolling(int number) => 'Die $number: rolling';

  @override
  String get scores => 'Scores';
  @override
  String get partyTitle => 'Summon the party';
  @override
  String get heroName => 'Player name';
  @override
  String get addHero => 'Add player';
  @override
  String removeHero(String name) => 'Remove $name';
  @override
  String moveHero(String name) => 'Move $name';
  @override
  String get moveUp => 'Move up';
  @override
  String get moveDown => 'Move down';
  @override
  String get orderHint => 'Table order: drag ≡ to change it';
  @override
  String get dragHandle => 'the handle';
  @override
  String get pastHeroes => 'Heroes of past quests';
  @override
  String get sameParty => 'Same party as last time';
  @override
  String playAgain(String game) => 'Play $game again';
  @override
  String get orNewQuest => 'Or a new quest';
  @override
  String get game => 'Game';
  @override
  String get anyGame => 'Another game';
  @override
  String get editGame => 'Edit';
  @override
  String get fewerSettings => 'Fewer settings';
  @override
  String get editOrDeleteGame => 'Edit or delete';
  @override
  String endsAtScore(int target) => 'Ends at $target';
  @override
  String roundCount(int n) => n == 1 ? '1 round' : '$n rounds';
  @override
  String categoryCount(int n) => '$n categories';
  @override
  String get ownGameName => 'Name of the game (optional)';
  @override
  String get ownGameHint => 'With a name, it will be in the list next time';
  @override
  String get renameGame => 'Name of the game';
  @override
  String replacesGame(String name) => 'Replaces your game $name';
  @override
  String get roundAtOnce => 'Points entered at the end of each round';
  @override
  String get saveGame => 'Save';
  @override
  String get yourGame => 'Your game';
  @override
  String get yourGames => 'Your games';
  @override
  String get builtInGames => 'Built-in games';
  @override
  String get deleteGame => 'Delete this game';
  @override
  String gameDeleted(String name) => '$name deleted';
  @override
  String gameName(KnownGame game) => switch (game) {
    KnownGame.sixNimmt => '6 nimmt!',
    KnownGame.sevenWonders => '7 Wonders',
    KnownGame.skyjo => 'Skyjo',
  };
  @override
  String get highestWins => 'Highest wins';
  @override
  String get lowestWins => 'Lowest wins';
  @override
  String get beginQuest => 'Begin the quest';
  @override
  String get addPlayer => 'Add a player';
  @override
  String get hallTitle => 'Hall of Legends';
  @override
  String get undo => 'Undo';
  @override
  String get endQuest => 'End the quest';
  @override
  String get end => 'End';
  @override
  String get newParty => 'New party';
  @override
  String get leaveQuest => 'Leave this quest? Its scores will be lost.';
  @override
  String get cancel => 'Cancel';
  @override
  String points(int n) => n.abs() == 1 ? '$n point' : '$n points';
  @override
  String changed(String name, int amount) =>
      '${amount > 0 ? '+' : ''}$amount for $name';
  @override
  String heroLabel(
    String name,
    int score,
    int rank, {
    required bool leader,
    int roundPoints = 0,
  }) => [
    name,
    points(score),
    'rank $rank',
    if (leader) 'leading',
    if (roundPoints != 0) thisRound(roundPoints),
  ].join(', ');
  @override
  String thisRound(int points) => '${points > 0 ? '+' : ''}$points this round';
  @override
  String clearRound(String name) => 'Clear the points of $name this round';
  @override
  String changeSign(String name) => 'Plus or minus for $name';
  @override
  String newHero(String name) => 'New hero: $name';
  @override
  String get forgetAHero => 'Forget a hero';
  @override
  String forgotten(String name) => '$name forgotten';
  @override
  String morePoint(String name, [int step = 1]) =>
      step == 1 ? 'One point more for $name' : '$step points more for $name';
  @override
  String lessPoint(String name, [int step = 1]) =>
      step == 1 ? 'One point less for $name' : '$step points less for $name';
  @override
  String editScore(String name) => 'Change the score of $name';
  @override
  String get add => 'Add';
  @override
  String get subtract => 'Subtract';
  @override
  String get victoryTitle => 'Victory';
  @override
  String triumph(List<String> names) =>
      '${_list(names, 'and')} ${names.length == 1 ? 'triumphs' : 'triumph'}!';
  @override
  String get rematch => 'Rematch';
  @override
  String get resumeQuest => 'Resume the quest';
  @override
  String get endsAt => 'Game ends at (optional)';
  @override
  String get noLimit => 'No limit';
  @override
  String get anyAmountHint => 'Tap a score to add any amount';
  @override
  String get undoLast => 'Undo the last change';
  @override
  String toGo(int points) => '${this.points(points)} to go';
  @override
  String round(int n) => 'Round $n';
  @override
  String roundInProgress(int n) => 'Round $n (now)';
  @override
  String get nextRound => 'Next round';
  @override
  String get enterPoints => 'Enter the points';
  @override
  String get endRound => 'End the round';
  @override
  String roundEnded(int n) => 'Round $n ended';
  @override
  String get scoreSheet => 'Score sheet';
  @override
  String get sheetTotal => 'Total';
  @override
  String categoryName(ScoreCategory category) => switch (category) {
    ScoreCategory.military => 'Military',
    ScoreCategory.treasury => 'Treasury',
    ScoreCategory.wonder => 'Wonder',
    ScoreCategory.civilian => 'Civilian',
    ScoreCategory.science => 'Science',
    ScoreCategory.commerce => 'Commerce',
    ScoreCategory.guilds => 'Guilds',
  };
  @override
  String categoryHint(ScoreCategory category) => switch (category) {
    ScoreCategory.military =>
      'Victory tokens, minus 1 per defeat. Can be negative.',
    ScoreCategory.treasury => '1 point for every 3 coins.',
    ScoreCategory.wonder => 'Points of the stages built.',
    ScoreCategory.civilian => 'Blue cards.',
    ScoreCategory.science =>
      'All your science symbols, on Wonder stages too. For each kind, their '
          'number squared: 1, 4, 9, 16, 25… Each set of 3 different '
          'symbols: 7 points.',
    ScoreCategory.commerce => 'Yellow cards.',
    ScoreCategory.guilds => 'Purple cards.',
  };
  @override
  String continueWith(String category) => 'Continue: $category';
  @override
  String nextCategory(String category) => 'Next: $category';
  @override
  String get seeSheet => 'See the sheet';
  @override
  String get correctHint => 'Tap a row to correct it';
  @override
  String stepOf(int n, int total) => '$n of $total';
  @override
  String get roundsLimit => 'Number of rounds (optional)';
  @override
  String roundOf(int n, int total) => 'Round $n of $total';
  @override
  String get lastRound => 'Last round!';
  @override
  String get records => 'Records';
  @override
  String get wins => 'Wins';
  @override
  String winsOutOf(int played) => 'of $played';
  @override
  String heroWins(String name, int wins, int played) =>
      '$name, $wins ${wins == 1 ? 'win' : 'wins'} out of $played';
  @override
  String nthWin(int n, String? game) {
    final suffix = switch (n % 100) {
      11 || 12 || 13 => 'th',
      _ => switch (n % 10) {
        1 => 'st',
        2 => 'nd',
        3 => 'rd',
        _ => 'th',
      },
    };
    return '${n == 1 ? 'First' : '$n$suffix'} win'
        '${game == null ? '' : ' at $game'}';
  }

  @override
  String get pastQuests => 'Past quests';
  @override
  String get noPastQuests => 'Your finished quests will be kept here.';
  @override
  String get allGames => 'All games';
  @override
  String get unnamedGame => 'Unnamed game';
  @override
  String get deleteQuest => 'Delete this quest';
  @override
  String get questDeleted => 'Quest deleted';
  @override
  String get questNotKept =>
      'This quest could not be kept: the storage may be full.';
  @override
  String get leaveAnyway => 'Leave anyway';
}

/// French typography puts a no-break space before : ! and ?.
class FrenchStrings extends Strings {
  const FrenchStrings();

  @override
  String get language => 'Langue';
  @override
  String get firstPlayer => 'Premier joueur';
  @override
  String get dice => 'Dés';
  @override
  String version(String version) => 'Version $version';
  @override
  String upToDate(String version) => 'Version $version · À jour';
  @override
  String updateTo(String version) =>
      'Nouvelle version $version · Mettre à jour';
  @override
  String get sandTimer => 'Sablier';
  @override
  String get musicOn => 'Mettre la musique';
  @override
  String get musicOff => 'Couper la musique';
  @override
  String get start => 'Lancer';
  @override
  String get pause => 'Pause';
  @override
  String get resume => 'Reprendre';
  @override
  String get again => 'Encore';
  @override
  String get timesUp => 'Temps écoulé\u00A0!';
  @override
  String get tapGlass => 'Touchez le sablier pour lancer ou mettre en pause';
  @override
  String timeLeft(String clock) => 'Sablier, il reste $clock';

  @override
  String get back => 'Retour';
  @override
  String get catBattle => 'Combat de chats';
  @override
  String get turnOrder => 'Ordre de jeu';
  @override
  String get newRoundHint => 'Touchez l’écran pour une nouvelle manche';
  @override
  String get fingerHint => 'Chaque joueur pose un doigt sur l’écran';
  @override
  String get catHint =>
      'Chaque joueur pose un doigt sur l’écran pour invoquer un chat guerrier';
  @override
  String get waitingHint => 'En attente d’autres joueurs…';
  @override
  String get battleInProgress => 'Combat de chats en cours';
  @override
  String get firstPlayerPicked => 'Premier joueur choisi';
  @override
  String get turnOrderPicked => 'Ordre de jeu choisi';
  @override
  String players(int n) => n == 1 ? '1 joueur' : '$n joueurs';
  @override
  String playersPickingSoon(int n) => '${players(n)}, tirage imminent';
  @override
  String get victory => 'Victoire\u00A0!';
  @override
  String get knockOut => 'KO\u00A0!';
  @override
  String get miss => 'Raté\u00A0!';
  @override
  String shout(CatPower power) => switch (power) {
    CatPower.fireball => 'Boule de feu\u00A0!',
    CatPower.lightning => 'Patte tonnerre\u00A0!',
    CatPower.frost => 'Souffle glacé\u00A0!',
    CatPower.sword => 'Coup d’épée\u00A0!',
    CatPower.fish => 'Baffe de poisson\u00A0!',
    CatPower.yarn => 'Pelote fatale\u00A0!',
  };

  @override
  String diceCount(int n) => n == 1 ? '1 dé' : '$n dés';
  @override
  String get roll => 'Lancer';
  @override
  String get rollAgain => 'Relancer';
  @override
  String get allDiceHeld => 'Tous les dés gardés';
  @override
  String reroll(int n) => 'Relancer ${diceCount(n)}';
  @override
  String get howItWorks => 'Comment ça marche';
  @override
  String get reset => 'Réinitialiser';
  @override
  String get fewerDice => 'Moins de dés';
  @override
  String get moreDice => 'Plus de dés';
  @override
  String get chooseDice => 'Choisissez vos dés, puis touchez Lancer';
  @override
  String get chooseDiceOrShake =>
      'Choisissez vos dés, puis touchez Lancer ou secouez le téléphone';
  @override
  String get allowShake => 'Lancer en secouant le téléphone';
  @override
  String get helpRoll =>
      'Choisissez le nombre de dés et leurs faces, puis touchez Lancer.';
  @override
  String get helpKeep =>
      'Touchez un dé pour le garder\u00A0: le prochain lancer n’y touche pas.';
  @override
  String get helpGold =>
      'Or\u00A0: la face la plus haute, une réussite critique.';
  @override
  String get helpRed => 'Rouge\u00A0: un 1, un échec critique.';
  @override
  String get helpByValue =>
      'Avec 3 dés ou plus, Par valeur compte chaque face.';
  @override
  String get helpReset =>
      'Réinitialiser commence un nouveau tour\u00A0: le compteur de lancers '
      'revient à zéro.';
  @override
  String get helpShake =>
      'Ou secouez le téléphone comme un gobelet\u00A0: les dés '
      's’entrechoquent, et tombent quand vous arrêtez.';
  @override
  String get soundOn => 'Mettre le son';
  @override
  String get soundOff => 'Couper le son';
  @override
  String get rolling => 'Lancer en cours';
  @override
  String totalOf(int total) => 'Total $total';
  @override
  String get total => 'TOTAL';
  @override
  String get byValue => 'PAR VALEUR';
  @override
  String get tapToKeep => 'Touchez un dé pour le garder au prochain lancer';
  @override
  String get shakeAgain => 'Secouez le téléphone pour relancer';
  @override
  String rollNumber(int n) => 'Lancer $n';
  @override
  String get criticalSuccess => 'Réussite critique';
  @override
  String get criticalFail => 'Échec critique';
  @override
  String die(int number, int value, {String? critical, bool kept = false}) => [
    'Dé $number\u00A0: $value',
    if (critical != null) critical.toLowerCase(),
    if (kept) 'gardé',
  ].join(', ');

  @override
  String dieRolling(int number) => 'Dé $number\u00A0: en cours de lancer';

  @override
  String get scores => 'Scores';
  @override
  String get partyTitle => 'Invoquez la troupe';
  @override
  String get heroName => 'Nom du joueur';
  @override
  String get addHero => 'Ajouter un joueur';
  @override
  String removeHero(String name) => 'Retirer $name';
  @override
  String moveHero(String name) => 'Déplacer $name';
  @override
  String get moveUp => 'Monter';
  @override
  String get moveDown => 'Descendre';
  @override
  String get orderHint =>
      'Ordre autour de la table : glissez ≡ pour le changer';
  @override
  String get dragHandle => 'la poignée';
  @override
  String get pastHeroes => 'Héros des quêtes passées';
  @override
  String get sameParty => 'La même troupe que la dernière fois';
  @override
  String playAgain(String game) => 'Rejouer à $game';
  @override
  String get orNewQuest => 'Ou une nouvelle quête';
  @override
  String get game => 'Jeu';
  @override
  String get anyGame => 'Autre jeu';
  @override
  String get editGame => 'Modifier';
  @override
  String get fewerSettings => 'Moins de réglages';
  @override
  String get editOrDeleteGame => 'Modifier ou supprimer';
  @override
  String endsAtScore(int target) => 'Fin à $target';
  @override
  String roundCount(int n) => n == 1 ? '1 manche' : '$n manches';
  @override
  String categoryCount(int n) => '$n catégories';
  @override
  String get ownGameName => 'Nom du jeu (facultatif)';
  @override
  String get ownGameHint =>
      'Avec un nom, il sera dans la liste la prochaine fois';
  @override
  String get renameGame => 'Nom du jeu';
  @override
  String replacesGame(String name) => 'Remplace votre jeu $name';
  @override
  String get roundAtOnce => 'Points saisis à la fin de chaque manche';
  @override
  String get saveGame => 'Enregistrer';
  @override
  String get yourGame => 'Votre jeu';
  @override
  String get yourGames => 'Vos jeux';
  @override
  String get builtInGames => "Jeux de l'app";
  @override
  String get deleteGame => 'Supprimer ce jeu';
  @override
  String gameDeleted(String name) => 'Jeu supprimé\u00A0: $name';
  @override
  String gameName(KnownGame game) => switch (game) {
    KnownGame.sixNimmt => '6 qui prend\u00A0!',
    KnownGame.sevenWonders => '7 Wonders',
    KnownGame.skyjo => 'Skyjo',
  };
  @override
  String get highestWins => 'Le plus haut gagne';
  @override
  String get lowestWins => 'Le plus bas gagne';
  @override
  String get beginQuest => 'Commencer la quête';
  @override
  String get addPlayer => 'Ajoutez un joueur';
  @override
  String get hallTitle => 'Salle des légendes';
  @override
  String get undo => 'Annuler';
  @override
  String get endQuest => 'Terminer la quête';
  @override
  String get end => 'Terminer';
  @override
  String get newParty => 'Nouvelle partie';
  @override
  String get leaveQuest =>
      'Quitter cette quête\u00A0? Ses scores seront perdus.';
  @override
  String get cancel => 'Annuler';
  // In French, 0 and 1 take the singular.
  @override
  String points(int n) => n.abs() <= 1 ? '$n point' : '$n points';
  @override
  String changed(String name, int amount) =>
      '${amount > 0 ? '+' : ''}$amount pour $name';
  @override
  String heroLabel(
    String name,
    int score,
    int rank, {
    required bool leader,
    int roundPoints = 0,
  }) => [
    name,
    points(score),
    'rang $rank',
    if (leader) 'en tête',
    if (roundPoints != 0) thisRound(roundPoints),
  ].join(', ');
  @override
  String thisRound(int points) =>
      '${points > 0 ? '+' : ''}$points cette manche';
  @override
  String clearRound(String name) =>
      'Effacer les points de $name pour cette manche';
  @override
  String changeSign(String name) => 'Plus ou moins pour $name';
  @override
  String newHero(String name) => 'Nouveau héros\u00A0: $name';
  @override
  String get forgetAHero => 'Oublier un héros';
  @override
  String forgotten(String name) => 'Héros oublié\u00A0: $name';
  @override
  String morePoint(String name, [int step = 1]) => step == 1
      ? 'Un point de plus pour $name'
      : '$step points de plus pour $name';
  @override
  String lessPoint(String name, [int step = 1]) => step == 1
      ? 'Un point de moins pour $name'
      : '$step points de moins pour $name';
  @override
  String editScore(String name) => 'Modifier le score de $name';
  @override
  String get add => 'Ajouter';
  @override
  String get subtract => 'Retirer';
  @override
  String get victoryTitle => 'Victoire';
  @override
  String triumph(List<String> names) =>
      '${_list(names, 'et')} '
      '${names.length == 1 ? 'triomphe' : 'triomphent'}\u00A0!';
  @override
  String get rematch => 'Revanche';
  @override
  String get resumeQuest => 'Reprendre la quête';
  @override
  String get endsAt => 'Fin de partie à (facultatif)';
  @override
  String get noLimit => 'Sans limite';
  @override
  String get anyAmountHint =>
      'Touchez un score pour ajouter n\'importe quel nombre';
  @override
  String get undoLast => 'Annuler le dernier changement';
  @override
  String toGo(int points) => 'encore ${this.points(points)}';
  @override
  String round(int n) => 'Manche $n';
  @override
  String roundInProgress(int n) => 'Manche $n (en cours)';
  @override
  String get nextRound => 'Manche suivante';
  @override
  String get enterPoints => 'Compter les points';
  @override
  String get endRound => 'Terminer la manche';
  @override
  String roundEnded(int n) => 'Manche $n terminée';
  @override
  String get scoreSheet => 'Feuille de score';
  @override
  String get sheetTotal => 'Total';
  @override
  String categoryName(ScoreCategory category) => switch (category) {
    ScoreCategory.military => 'Conflits',
    ScoreCategory.treasury => 'Trésor',
    ScoreCategory.wonder => 'Merveille',
    ScoreCategory.civilian => 'Civils',
    ScoreCategory.science => 'Sciences',
    ScoreCategory.commerce => 'Commerce',
    ScoreCategory.guilds => 'Guildes',
  };
  @override
  String categoryHint(ScoreCategory category) => switch (category) {
    ScoreCategory.military =>
      'Jetons victoire, moins 1 par défaite. Peut être négatif.',
    ScoreCategory.treasury => '1 point pour 3 pièces.',
    ScoreCategory.wonder => 'Points des étapes construites.',
    ScoreCategory.civilian => 'Cartes bleues.',
    ScoreCategory.science =>
      'Tous vos symboles scientifiques, étapes de la merveille comprises. '
          'Pour chaque sorte, leur nombre au carré\u00A0: 1, 4, 9, 16, 25… '
          'Chaque groupe de 3 symboles différents\u00A0: 7 points.',
    ScoreCategory.commerce => 'Cartes jaunes.',
    ScoreCategory.guilds => 'Cartes violettes.',
  };
  @override
  String continueWith(String category) => 'Continuer\u00A0: $category';
  @override
  String nextCategory(String category) => 'Suivant\u00A0: $category';
  @override
  String get seeSheet => 'Voir la feuille';
  @override
  String get correctHint => 'Touchez une ligne pour la corriger';
  @override
  String stepOf(int n, int total) => '$n sur $total';
  @override
  String get roundsLimit => 'Nombre de manches (facultatif)';
  @override
  String roundOf(int n, int total) => 'Manche $n sur $total';
  @override
  String get lastRound => 'Dernière manche\u00A0!';
  @override
  String get records => 'Palmarès';
  @override
  String get wins => 'Victoires';
  @override
  String winsOutOf(int played) => 'sur $played';
  // In French, 0 and 1 take the singular.
  @override
  String heroWins(String name, int wins, int played) =>
      '$name, $wins ${wins <= 1 ? 'victoire' : 'victoires'} sur $played';
  @override
  String nthWin(int n, String? game) =>
      '${n == 1 ? 'Première' : '${n}e'} victoire'
      '${game == null ? '' : ' à $game'}';
  @override
  String get pastQuests => 'Quêtes passées';
  @override
  String get noPastQuests => 'Vos quêtes terminées seront gardées ici.';
  @override
  String get allGames => 'Tous les jeux';
  @override
  String get unnamedGame => 'Jeu sans nom';
  @override
  String get deleteQuest => 'Supprimer cette quête';
  @override
  String get questDeleted => 'Quête supprimée';
  @override
  String get questNotKept =>
      "Cette quête n'a pas pu être gardée\u00A0: le stockage est peut-être "
      'plein.';
  @override
  String get leaveAnyway => 'Quitter quand même';
}

class _StringsDelegate extends LocalizationsDelegate<Strings> {
  const _StringsDelegate();

  @override
  bool isSupported(Locale locale) => Strings.supportedLocales.any(
    (l) => l.languageCode == locale.languageCode,
  );

  @override
  Future<Strings> load(Locale locale) =>
      SynchronousFuture(Strings.forLocale(locale));

  @override
  bool shouldReload(_StringsDelegate old) => false;
}
