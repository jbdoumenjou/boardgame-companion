# Boardgame Companion

Helpers for our board game nights. Android only for now; iOS may come later.

- **First player**: every player puts a finger on the screen; one is picked at
  random. In the cat battle mode (🐾 button), every finger summons a tiny cat
  warrior; the cats fight with random spells until only the first player's
  cat is left standing. All drawings are made in code: no third-party assets.

<p align="center">
  <img src="docs/images/cat-battle.gif" alt="Four cats summoned around the screen fight with a fish slap and spells until the green cat is crowned" width="300">
</p>

## Install on Android

No Play Store needed. Takes two minutes, on any phone with Android 7 or newer.

1. **On your phone**, open this link:
   <https://github.com/jbdoumenjou/boardgame-companion/releases/latest>
2. Tap the file whose name ends in **.apk** to download it.
3. When the download ends, tap **Open**.
4. If the phone asks, allow installing apps from this source, then go back.
5. Tap **Install**, then **Open**. Done!

If a warning says the app is unknown, tap **More details**, then
**Install anyway**: it only means the app is not on the Play Store.

**A new version is out?** Do the same steps. It replaces the old one and
keeps everything; no need to uninstall.

**It does not install?** Uninstall the app, then try again.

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
