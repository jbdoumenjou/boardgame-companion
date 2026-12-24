# Boardgame Companion

<p align="center"><img src="docs/images/icon.png" alt="App icon: a golden twenty-sided die with cat ears over a rune circle" width="128"></p>

Helpers for our board game nights. An Android app, and a web version for
iPhones and other phones.

- **First player**: every player puts a finger on the screen; one is picked at
  random. In the cat battle mode (🐾 button), every finger summons a tiny cat
  warrior; the cats fight with random spells until only the first player's
  cat is left standing. All drawings are made in code: no third-party assets.

<p align="center">
  <img src="docs/images/cat-battle.gif" alt="Four cats summoned around the screen fight with a fish slap and spells until the green cat is crowned" width="300">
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
  - **Help:** the ? button explains it all in a few lines.

<p align="center">
  <img src="docs/images/dice.gif" alt="Four twenty-sided dice tumble on a rune mat: two land on a golden 20, one on a red 1. A 20 is kept, the others are rerolled, then the turn is reset" width="300">
</p>

- **Scores**: keep the score of any game in the Hall of Legends.
  - **Party:** type each name; every hero gets a cat warrior, among 660.
    One field finds or makes a hero: past heroes are suggested as you
    type ("lea" finds Léa, with the same cat), then "+ New hero". The ✕
    on a past hero's chip forgets them.
  - **Score:** −10 −5 −1 +1 +5 +10 under each hero; hold one to repeat.
    Tap a score for any amount.
  - **Undo:** the bar under the screen, or the ↶ button, takes it back.
  - **Rounds:** each hero shows the points made this round; its ✕ clears
    them. "Next round", at the bottom of the screen, files them; the score sheet shows them round by round, with totals,
    like on paper.
  - **Ranks:** the leader wears the crown. Rows move to their rank a moment
    after the last tap, never under a finger. Highest or lowest wins.
  - **End:** optional, a goal or a number of rounds, whichever comes
    first. When the lowest wins, the goal is the limit (Skyjo at 100).
  - **Large text** and **saved** games: a game survives the phone closing
    the app.

<p align="center">
  <img src="docs/images/scores.gif" alt="Arya, Saori and Olivia are picked from past heroes as their names are typed, and Tom is made with + New hero. In the Hall of Legends, taps on +10, +5 and +1 add points, the rows move to their rank and the leader is crowned. Next round, more points, the score sheet, then Arya triumphs" width="300">
</p>

- **Sand timer**: a turn timer for Pictionary, Time's Up or Boggle.
  - Pick 30 s, 1, 2, 3 or 5 minutes, then tap the hourglass or the big
    button to start or pause.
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
<https://jbdoumenjou.github.io/boardgame-companion/>: install that link, not
the guide. A step-by-step guide, for the family, is in
[English](https://jbdoumenjou.github.io/boardgame-companion/guide/en/) and
[French](https://jbdoumenjou.github.io/boardgame-companion/guide/). To keep the app on
the home screen:

- **iPhone or iPad:** open the link in **Safari**, tap **Share**, then
  **Add to Home Screen**, then **Add**.
- **Android:** open the link in **Chrome**, tap **⋮**, then
  **Add to Home screen** (the APK above does more, though).

The web version does less than the Android app:

- on an iPhone, Safari must allow the shaking first: on the dice screen,
  tap **Roll by shaking the phone**, then **Allow**;
- the sand timer has no music. It rings at the end, but an iPhone on
  silent may mute the ring. The screen stays on while the sand runs, where
  the browser allows it; if it turns off anyway, the sand pauses;
- vibrations depend on the browser: none on an iPhone.

Names and scores stay in the browser; open the app from the home screen
icon, or Safari may clear them after a few weeks without a visit. It updates by
itself, a new version comes with each release.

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
