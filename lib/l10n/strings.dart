import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../features/first_player/cat_battle.dart';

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

  // First player
  String get back;
  String get catBattle;
  String get newRoundHint;
  String get fingerHint;
  String get catHint;
  String get waitingHint;
  String get battleInProgress;
  String get firstPlayerPicked;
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
  String get helpRoll;
  String get helpKeep;
  String get helpGold;
  String get helpRed;
  String get helpByValue;
  String get helpReset;
  String get rolling;
  String totalOf(int total);
  String get total;
  String get byValue;
  String get tapToKeep;
  String rollNumber(int n);
  String get criticalSuccess;
  String get criticalFail;
  String die(int number, int value, {String? critical, bool kept = false});
}

class EnglishStrings extends Strings {
  const EnglishStrings();

  @override
  String get language => 'Language';
  @override
  String get firstPlayer => 'First player';
  @override
  String get dice => 'Dice';

  @override
  String get back => 'Back';
  @override
  String get catBattle => 'Cat battle';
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
  String get back => 'Retour';
  @override
  String get catBattle => 'Combat de chats';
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
