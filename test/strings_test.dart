import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/l10n/language_setting.dart';
import 'package:boardgame_companion/l10n/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every text of [s], so that both languages are checked whole.
List<String> everyText(Strings s) => [
  s.language,
  s.firstPlayer,
  s.dice,
  s.back,
  s.catBattle,
  s.newRoundHint,
  s.fingerHint,
  s.catHint,
  s.waitingHint,
  s.battleInProgress,
  s.firstPlayerPicked,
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
  s.helpRoll,
  s.helpKeep,
  s.helpGold,
  s.helpRed,
  s.helpByValue,
  s.helpReset,
  s.rolling,
  s.totalOf(12),
  s.total,
  s.byValue,
  s.tapToKeep,
  s.rollNumber(2),
  s.criticalSuccess,
  s.criticalFail,
  s.die(1, 20, critical: s.criticalSuccess, kept: true),
];

void main() {
  test('English and French have every text, and differ', () {
    final en = everyText(const EnglishStrings());
    final fr = everyText(const FrenchStrings());
    expect(en.where((t) => t.trim().isEmpty), isEmpty);
    expect(fr.where((t) => t.trim().isEmpty), isEmpty);
    // A few texts are the same in both languages, like TOTAL.
    var same = 0;
    for (var i = 0; i < en.length; i++) {
      if (en[i] == fr[i]) same++;
    }
    expect(same, lessThan(4));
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
    expect(LanguageSetting().value, isNull);
    expect(LanguageSetting(saved: 'fr').value, const Locale('fr'));

    final saved = <String>[];
    final setting = LanguageSetting(save: (code) async => saved.add(code));
    await setting.choose(const Locale('fr'));
    expect(setting.value, const Locale('fr'));
    expect(saved, ['fr']);

    // Without storage, the choice still applies until the app closes.
    final memory = LanguageSetting();
    await memory.choose(const Locale('en'));
    expect(memory.value, const Locale('en'));
  });

  test('opens the saved choice', () async {
    final saved = <String>[];
    final setting = await LanguageSetting.open(
      () async => (saved: 'fr', save: (String code) async => saved.add(code)),
    );
    expect(setting.value, const Locale('fr'));
    await setting.choose(const Locale('en'));
    expect(saved, ['en']);
  });

  test('a storage that cannot be read follows the phone', () async {
    final setting = await LanguageSetting.open(
      () async => throw PlatformException(code: 'broken'),
    );
    expect(setting.value, isNull);
  });

  test('a failed save keeps the choice for this session', () async {
    final setting = LanguageSetting(
      save: (_) async => throw PlatformException(code: 'full'),
    );
    await setting.choose(const Locale('fr'));
    expect(setting.value, const Locale('fr'));
  });
}
