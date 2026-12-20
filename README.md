# Boardgame Companion

Helpers for our board game nights. Android only for now; iOS may come later.

- **First player**: every player puts a finger on the screen; one is picked at
  random. In the cat battle mode (🐾 button), every finger summons a tiny cat
  warrior; the cats fight with random spells until only the first player's
  cat is left standing. All drawings are made in code: no third-party assets.

## Install on Android

The app is not on the Play Store: you install it from this page, in a few
taps. It needs Android 7.0 or newer.

1. **On your phone**, open the
   [latest release](https://github.com/jbdoumenjou/boardgame-companion/releases/latest).
2. Under **Assets**, tap `boardgame-companion-<version>.apk` to download it.
   Ignore the `.sha256` file and the "Source code" archives.
3. Open the downloaded file, from the browser's notification or the
   **Files** app.
4. The first time, Android blocks apps from unknown sources: tap
   **Settings**, turn on **Allow from this source**, then go back.
5. Tap **Install**, then **Open**.

If Google Play Protect warns about an unknown app, tap **More details →
Install anyway**: the app is not on the Play Store, so Google has never seen
it. Once installed, you can turn **Allow from this source** off again.

### Update

Install the new version the same way: it replaces the old one and keeps its
data. The app does not update itself; watch the
[releases](https://github.com/jbdoumenjou/boardgame-companion/releases) page,
or on GitHub choose **Watch → Custom → Releases** to get an email.

### If it does not install

- **"App not installed"** or **"package conflicts"**: another copy, such as a
  developer build, is signed with a different key. Uninstall the app, then
  install the APK again.
- **"There was a problem parsing the package"**: the download is incomplete,
  or the phone runs Android older than 7.0. Download the file again.

To check that an APK really comes from this project, compare its signing
certificate with the fingerprint in
[docs/release.md](docs/release.md#check-a-downloaded-apk).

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
