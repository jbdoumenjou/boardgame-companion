# Release builds

Release APKs are signed with an upload key that never goes into git.
Android only installs an update signed with the same key as the installed
app: losing the key means everyone has to uninstall and lose the app's data.

## Setup on a new machine

1. Restore the keystore from your backup, for example to
   `~/.android-keys/boardgame-companion.jks`.
2. Create `android/key.properties` (ignored by git):

   ```properties
   storeFile=/home/<you>/.android-keys/boardgame-companion.jks
   storePassword=<password>
   keyAlias=upload
   keyPassword=<password>
   ```

Without this file, release builds fall back to the debug key.

## Share a new version

1. Raise `version` in `pubspec.yaml` (for example `0.2.0+2`): Android refuses
   an update whose build number (after `+`) is not higher.
2. `flutter build apk --release`
3. Share `build/app/outputs/flutter-apk/app-release.apk`.
