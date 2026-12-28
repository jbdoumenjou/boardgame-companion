import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/score/games.dart';
import 'package:boardgame_companion/l10n/language_setting.dart';
import 'package:boardgame_companion/l10n/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardgame_companion/shared/store.dart';

import 'helpers.dart';

import 'package:material_ui/material_ui.dart';

/// Every text of [s], so that both languages are checked whole.
List<String> everyText(Strings s) => [
  s.language,
  s.firstPlayer,
  s.dice,
  s.sandTimer,
  s.musicOn,
  s.musicOff,
  s.start,
  s.pause,
  s.resume,
  s.again,
  s.timesUp,
  s.tapGlass,
  s.timeLeft('0:42'),
  s.back,
  s.catBattle,
  s.turnOrder,
  s.newRoundHint,
  s.fingerHint,
  s.catHint,
  s.waitingHint,
  s.battleInProgress,
  s.firstPlayerPicked,
  s.turnOrderPicked,
  s.players(3),
  s.playersPickingSoon(3),
  s.victory,
  s.knockOut,
  s.miss,
  for (final power in CatPower.values) s.shout(power),
  s.diceCount(1),
  s.diceCount(2),
  s.roll,
  s.rollAgain,
  s.allDiceHeld,
  s.reroll(1),
  s.reroll(3),
  s.howItWorks,
  s.reset,
  s.fewerDice,
  s.moreDice,
  s.chooseDice,
  s.chooseDiceOrShake,
  s.allowShake,
  s.helpRoll,
  s.helpKeep,
  s.helpGold,
  s.helpRed,
  s.helpByValue,
  s.helpReset,
  s.helpShake,
  s.soundOn,
  s.soundOff,
  s.rolling,
  s.totalOf(12),
  s.total,
  s.byValue,
  s.tapToKeep,
  s.shakeAgain,
  s.rollNumber(2),
  s.criticalSuccess,
  s.criticalFail,
  s.die(1, 20, critical: s.criticalSuccess, kept: true),
  s.dieRolling(1),
  s.scores,
  s.partyTitle,
  s.heroName,
  s.addHero,
  s.removeHero('Léa'),
  s.moveHero('Léa'),
  s.moveUp,
  s.moveDown,
  s.orderHint,
  s.dragHandle,
  s.pastHeroes,
  s.sameParty,
  s.game,
  s.anyGame,
  s.editGame,
  s.editOrDeleteGame,
  s.gameRules(lowestWins: true, target: 100, rounds: 5),
  s.gameRules(lowestWins: false, rounds: 7, categories: 7),
  s.roundCount(1),
  s.ownGameName,
  s.ownGameHint,
  s.renameGame,
  s.replacesGame('Belote'),
  s.roundAtOnce,
  s.saveGame,
  s.yourGame,
  s.yourGames,
  s.builtInGames,
  s.deleteGame,
  s.gameDeleted('Belote'),
  for (final game in KnownGame.values) s.gameName(game),
  s.highestWins,
  s.lowestWins,
  s.beginQuest,
  s.addPlayer,
  s.hallTitle,
  s.undo,
  s.endQuest,
  s.end,
  s.newParty,
  s.leaveQuest,
  s.cancel,
  s.points(0),
  s.changed('Léa', 5),
  s.heroLabel('Léa', 3, 1, leader: true),
  s.morePoint('Léa'),
  s.lessPoint('Léa'),
  s.morePoint('Léa', 5),
  s.lessPoint('Léa', 5),
  s.editScore('Léa'),
  s.add,
  s.subtract,
  s.victoryTitle,
  s.triumph(['Léa']),
  s.rematch,
  s.resumeQuest,
  s.endsAt,
  s.noLimit,
  s.anyAmountHint,
  s.undoLast,
  s.toGo(30),
  s.round(2),
  s.roundInProgress(3),
  s.nextRound,
  s.roundEnded(2),
  s.scoreSheet,
  s.sheetTotal,
  for (final category in ScoreCategory.values) ...[
    s.categoryName(category),
    s.categoryHint(category),
  ],
  s.continueWith('X'),
  s.nextCategory('X'),
  s.seeSheet,
  s.correctHint,
  s.stepOf(2, 7),
  s.roundsLimit,
  s.roundOf(3, 10),
  s.lastRound,
  s.thisRound(15),
  s.clearRound('Léa'),
  s.changeSign('Léa'),
  s.newHero('Léa'),
  s.forgetAHero,
  s.fewerSettings,
  s.orNewQuest,
  s.playAgain('Belote'),
  s.forgotten('Léa'),
  s.records,
  s.wins,
  s.winsOutOf(7),
  s.heroWins('Léa', 3, 7),
  s.nthWin(1, 'Skyjo'),
  s.nthWin(3, null),
  s.pastQuests,
  s.noPastQuests,
  s.allGames,
  s.unnamedGame,
  s.deleteQuest,
  s.questDeleted,
  s.questNotKept,
  s.leaveAnyway,
];

void main() {
  test('science counts every symbol, and any number of the same one', () {
    for (final (s, wonder) in [
      (const EnglishStrings(), 'Wonder stages'),
      (const FrenchStrings(), 'étapes de la merveille'),
    ]) {
      final hint = s.categoryHint(ScoreCategory.science);
      expect(hint, contains(wonder));
      expect(hint, contains('1, 4, 9, 16, 25…'));
      expect(hint, contains('7 points'));
    }
  });

  test('English and French have every text, and differ', () {
    final en = everyText(const EnglishStrings());
    final fr = everyText(const FrenchStrings());
    expect(en.where((t) => t.trim().isEmpty), isEmpty);
    expect(fr.where((t) => t.trim().isEmpty), isEmpty);
    // Only these are the same in both languages; any other is untranslated.
    expect(
      {
        for (var i = 0; i < en.length; i++)
          if (en[i] == fr[i]) en[i],
      },
      {
        'TOTAL',
        'Total',
        'Total 12',
        'Scores',
        'Pause',
        'Skyjo',
        '7 Wonders',
        'Commerce',
      },
    );
  });

  test('counts and screen reader labels read naturally', () {
    const en = EnglishStrings();
    const fr = FrenchStrings();
    expect([en.diceCount(1), en.diceCount(2)], ['1 die', '2 dice']);
    expect([fr.diceCount(1), fr.diceCount(2)], ['1 dé', '2 dés']);
    expect(en.reroll(1), 'Reroll 1 die');
    expect(fr.reroll(3), 'Relancer 3 dés');
    expect(
      en.die(2, 20, critical: en.criticalSuccess, kept: true),
      'Die 2: 20, critical success, kept',
    );
    expect(fr.die(1, 7), 'Dé 1\u00A0: 7');
    expect(
      fr.die(1, 1, critical: fr.criticalFail),
      'Dé 1\u00A0: 1, échec critique',
    );
  });

  test('score texts read naturally', () {
    const en = EnglishStrings();
    const fr = FrenchStrings();
    expect(
      [en.points(1), en.points(0), en.points(-1)],
      ['1 point', '0 points', '-1 point'],
    );
    // In French, 0 takes the singular.
    expect([fr.points(0), fr.points(2)], ['0 point', '2 points']);
    expect(
      [en.changed('Léa', 5), en.changed('Léa', -2)],
      ['+5 for Léa', '-2 for Léa'],
    );
    expect(fr.changed('Léa', 5), '+5 pour Léa');
    expect(
      en.heroLabel('Léa', 3, 1, leader: true),
      'Léa, 3 points, rank 1, leading',
    );
    expect(fr.heroLabel('Léa', 1, 2, leader: false), 'Léa, 1 point, rang 2');
    expect(en.triumph(['Léa']), 'Léa triumphs!');
    expect(en.triumph(['Léa', 'Hugo', 'Tom']), 'Léa, Hugo and Tom triumph!');
    expect(fr.triumph(['Léa', 'Hugo']), 'Léa et Hugo triomphent\u00A0!');
    expect(
      [en.heroWins('Léa', 1, 7), en.heroWins('Léa', 0, 7)],
      ['Léa, 1 win out of 7', 'Léa, 0 wins out of 7'],
    );
    expect(
      [fr.heroWins('Léa', 0, 7), fr.heroWins('Léa', 2, 7)],
      ['Léa, 0 victoire sur 7', 'Léa, 2 victoires sur 7'],
    );
    expect(
      [
        for (final n in [1, 2, 3, 4, 11, 12, 13, 21]) en.nthWin(n, null),
      ],
      [
        for (final n in ['First', '2nd', '3rd', '4th', '11th', '12th', '13th'])
          '$n win',
        '21st win',
      ],
    );
    expect(en.nthWin(2, 'Skyjo'), '2nd win at Skyjo');
    expect(fr.nthWin(1, 'Skyjo'), 'Première victoire à Skyjo');
    expect(fr.nthWin(3, null), '3e victoire');
  });

  test('French for French, English for anything else', () async {
    expect(Strings.forLocale(const Locale('fr', 'CA')), isA<FrenchStrings>());
    expect(Strings.forLocale(const Locale('de')), isA<EnglishStrings>());
    expect(Strings.delegate.isSupported(const Locale('fr', 'BE')), isTrue);
    expect(Strings.delegate.isSupported(const Locale('de')), isFalse);
    expect(
      await Strings.delegate.load(const Locale('fr')),
      isA<FrenchStrings>(),
    );
    expect(Strings.delegate.shouldReload(Strings.delegate), isFalse);
  });

  test('the language choice is restored and saved', () async {
    expect(LanguageSetting(MemoryStore()).value, isNull);
    final store = MemoryStore({LanguageSetting.key: 'fr'});
    final setting = LanguageSetting(store);
    expect(setting.value, const Locale('fr'));

    await setting.choose(const Locale('en'));
    expect(setting.value, const Locale('en'));
    expect(store.read(LanguageSetting.key), 'en');
  });

  test('a failed save keeps the choice for this session', () async {
    final setting = LanguageSetting(FullStore());
    await setting.choose(const Locale('fr'));
    expect(setting.value, const Locale('fr'));
  });
}
