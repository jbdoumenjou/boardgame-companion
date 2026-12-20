# Boardgame Companion

Helpers for our board game nights, for Android and iOS.

- **First player**: every player puts a finger on the screen; one is picked at
  random. In the cat battle mode (🐾 button), every finger summons a tiny cat
  warrior; the cats fight with random spells until only the first player's
  cat is left standing. All drawings are made in code: no third-party assets.

## Install

Android: download the APK from the latest
[release](https://github.com/jbdoumenjou/boardgame-companion/releases/latest)
and open it on your phone. Android asks to allow installs from that app once.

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
