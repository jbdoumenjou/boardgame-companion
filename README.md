# Boardgame Companion

<p align="center"><img src="docs/images/icon.png" alt="App icon: a golden twenty-sided die with cat ears over a rune circle" width="128"></p>

<p align="center">
  <a href="https://github.com/jbdoumenjou/boardgame-companion/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://github.com/jbdoumenjou/boardgame-companion/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <a href="https://github.com/jbdoumenjou/boardgame-companion/releases/latest"><img src="https://img.shields.io/github/v/release/jbdoumenjou/boardgame-companion" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/jbdoumenjou/boardgame-companion" alt="Licence: AGPL-3.0"></a>
</p>

Helpers for our board game nights. An Android app, and a web version for
iPhones and other phones: see the install guide in
[English](https://jbdoumenjou.github.io/boardgame-companion/guide/en/) or
[French](https://jbdoumenjou.github.io/boardgame-companion/guide/).

- **First player**: every player puts a finger on the screen; one is picked at
  random. In the cat battle mode (🐾 button), every finger summons a tiny cat
  warrior; the cats fight with random spells until only the first player's
  cat is left standing. The 1-2-3 button, off at first, shows every player's
  place in the turn order, with or without cats: in a battle, the first cat
  knocked out plays last. All drawings are made in code: no third-party assets.

<p align="center">
  <img src="docs/images/cats.gif" alt="Four cats summoned around the screen fight with a fish slap and spells until one cat is crowned, then each finger's circle shows its place in the turn order" width="300">
</p>

- **Dice**: roll 1 to 20 dice of 3, 4, 6, 8, 10, 12, 20 or 100 sides on a
  heroic fantasy mat, where a rune circle lights up as the dice tumble.
  - **Dice cup:** shake the phone like a dice cup. The dice rattle and
    the phone ticks at every jolt; they land when you stop. The
    accelerometer is read only while the dice are on screen, and the Roll
    button stays.
  - **Criticals:** the highest face lands in gold with a burst of light; a 1
    lands in cracked red and shudders.
  - **Keep dice:** tap a die to seal it; the next roll leaves it as it is, as
    in Yahtzee.
  - **Turns:** a badge counts the rolls; the ↻ button starts a new turn.
  - **Dice pools:** with 3 dice or more, a count per face.
  - The number and kind of dice are kept for the next time.
  - **Help:** the ? button explains it all in a few lines.

<p align="center">
  <img src="docs/images/dice.gif" alt="Four twenty-sided dice tumble on a rune mat: two land on a golden 20, one on a red 1. A 20 is kept, the others are rerolled, then the turn is reset" width="300">
</p>

- **Scores**: keep the score of any game in the Hall of Legends.
  - **Play again:** the card on top plays the last game again in one tap,
    with the same party. Skyjo and the like start with their usual settings,
    a game of your own with its saved ones. The card is there for a game
    with a name, until someone joins a new party.
  - **Party:** choose the game, then type each name; every hero gets a cat
    warrior, among 660. One field finds or makes a hero: past heroes are
    suggested as you type ("lea" finds Léa, with the same cat), then
    "+ New hero". The button beside "Heroes of past quests" forgets one.
    "Same party as last time" brings back everyone from the last quest of
    the chosen game. Drag the handle in front of a hero, or hold their card
    anywhere but the ✕ and drag it, to put the party in table order. Tap
    the handle to move them up or down.
    "Begin the quest" stays at the bottom of the screen where there is room,
    and takes a name still in the field.
  - **Score:** −10 −5 −1 +1 +5 +10 under each hero; hold one to repeat.
    Tap a score for any amount.
  - **Undo:** the bar under the screen, or the ↶ button, takes it back.
  - **Rounds:** each hero shows the points made this round; its ✕ clears
    them. "Next round", at the bottom of the screen, files them; the score sheet shows them round by round, with totals,
    like on paper.
  - **Ranks:** the leader wears the crown. Rows keep their place for the
    whole round, so you can go round the table, then move to their rank as
    the round ends. Highest or lowest wins.
  - **Game:** choose Skyjo, 6 nimmt! or 7 Wonders and its scoring is
    set. For another game, tap "Edit" to set it yourself.
  - **7 Wonders:** counted once, at the end, on a sheet with its 7
    categories. Type everyone's points for one, then "Next", with a
    reminder of how each is counted. The totals follow, and tapping a row
    corrects it. Tied heroes share the victory: coins do not decide.
  - **Your own games:** give any game a name, and it is in the list the
    next time, with its settings and its last party. Your games come above
    the built-in ones, the last one played first. "Edit or delete" changes
    its settings, renames it or deletes it.
  - **A whole round at once:** in Skyjo, 6 nimmt! and any game with
    "Points entered at the end of each round" on, "Enter the points"
    takes everyone's points in table order; an empty field counts 0. Undo
    takes the whole round back, and keeps what you typed so you can
    correct it. Or use the buttons under each hero, then "Next round".
    An iPhone's number keyboard has no minus sign: there, ± in each field
    puts one.
  - **End:** optional, a goal or a number of rounds, whichever comes
    first. When the lowest wins, the goal is the limit. A game whose
    points are entered round by round ends with the round in which a hero
    reaches it. That is the default when you type a goal: turn "Points
    entered at the end of each round" off for a game that stops at once.
    The Hall shows how the game is won and ends. "End", at the
    bottom of the screen, ends it at any time; the victory screen can
    resume it.
  - **Records:** each hero's wins, then the past quests, for all games or
    for one. Tap a quest to see its score sheet, or to delete it. A quest
    is kept once it ends and you leave its victory screen; one left
    before its end is not. Tied winners each win, and a quest alone
    counts no win. The last 500 quests are kept, and wins are counted on
    them. The victory screen says "3rd win at Skyjo".
  - **Large text** and **saved** games: a game survives the phone closing
    the app, with the points being typed for a round. So does the party
    being made, with its game and settings: go and pick the first player,
    then come back.
  - The screen stays on during a quest, where the phone allows it, until
    10 minutes go by without a touch.

<p align="center">
  <img src="docs/images/scores.gif" alt="Arya, Saori and Olivia are picked from past heroes, and Tom is made with + New hero, then dragged to second place at the table, for 3 rounds. In the Hall of Legends, points are added round the table: the crown follows the leader while the rows keep their place, and Next round slides them to their rank. A second round, the score sheet, the last round, then Arya triumphs, with a first win" width="300">
</p>

- **Sand timer**: a turn timer for Pictionary, Time's Up or Boggle.
  - Pick 30 s, 1, 2, 3 or 5 minutes, then tap the hourglass or the big
    button to start or pause. The duration is kept for the next time.
  - A snail phone with a cat's face sits on the glass, and tiny cats
    tumble through the neck with the sand. The glass turns red for the
    last 5 seconds. Then the snail rings, "purupurupuru… gacha!", and
    picks up, and the phone vibrates.
  - A little chiptune, made by the app, speeds up as the sand runs out.
    The note button in the top bar turns it off.
  - The screen stays on while the sand runs.
  - Switching to another app or locking the phone pauses the sand; tap
    Resume when you are back.

<p align="center">
  <img src="docs/images/timer.gif" alt="A golden hourglass with a snail phone on top, a snail with a cat's face and a receiver on its shell: 30 seconds are picked and started, tiny cats tumble through the neck and pile up below, the glass turns red and the snail fidgets in the last seconds, then it rings, shaking, and picks up the receiver: Time's up" width="300">
</p>

The app speaks English and French. It follows the phone's language; the
language button on the home screen switches it, and the app remembers the
choice.

With a screen reader, like TalkBack on Android, the app reads out the dice
once they land, that a first player is picked, and the end of the timer.

With the phone's animations removed, the picked player shows at once, without
the cats' fight; the dice wait out of sight until the shake ends; and only the
sand moves in the timer, which still rings and vibrates.

## Install on Android

No Play Store needed. Takes two minutes, on any phone with Android 7 or newer.

1. **On your phone**, open this link:
   <https://github.com/jbdoumenjou/boardgame-companion/releases/latest>
2. Tap the file whose name ends in **.apk** to download it.
3. When the download ends, tap **Open**.
4. If the phone asks, allow installing apps from this source, then go back.
   On Android 7, turn on **Settings → Security → Unknown sources** instead,
   and turn it off again when you are done, even if the install fails or you
   cancel.
5. Tap **Install**, then **Open**. Done!

If Play Protect offers to scan the app, let it scan. If it says the app may be
harmful or blocks the install, **stop** and ask for help.

**A new version is out?** The bottom of the home screen says so: tap
**New version … · Update** to open the download page, then do the same
steps. It replaces the old one and keeps everything; no need to uninstall.

Otherwise the bottom of the home screen shows the installed version, with
"Up to date" once GitHub has answered. To know, the app asks GitHub for the
latest version once when it starts. The request carries no game data, no
names and not even the installed version; like any website, GitHub sees the
phone's IP address. Without a connection, the app shows only its version.

**It does not install?** Download the `.apk` again from the link above and
retry. If it still fails, keep the app you already have and ask for help,
with the exact error message.

To ask for help, contact the person who shared this page with you, or
[open an issue](https://github.com/jbdoumenjou/boardgame-companion/issues).

## On an iPhone, or any other phone

The app also runs in the web browser, at
<https://jbdoumenjou.github.io/boardgame-companion/>. The install guide,
available in [English](https://jbdoumenjou.github.io/boardgame-companion/guide/en/)
and [French](https://jbdoumenjou.github.io/boardgame-companion/guide/), shows
how to add the app to your home screen and explains how the web and Android
versions differ. Names and scores stay in the browser, and the web
version updates by itself with each release.

Like any website, GitHub sees the phone's IP address when the page loads.
So does Google, as the page fetches its fonts from fonts.gstatic.com.

## Develop

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install).

```sh
flutter run   # on a connected phone or emulator
make help     # list the available commands
make ci       # formatting, analyzer, tests with coverage
```

To build an APK to share, see [docs/release.md](docs/release.md).

Rules for contributors and coding agents: [AGENTS.md](AGENTS.md).

## Licence

Copyright (c) 2026 jbdoumenjou.

Licensed under the [GNU Affero General Public License v3.0 or later](LICENSE)
(`AGPL-3.0-or-later`). Contributions are accepted under the same licence.
