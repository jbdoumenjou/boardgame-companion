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

## Publish a release

Pushing a tag `vX.Y.Z` runs [release.yml](../.github/workflows/release.yml):
it checks that the tag matches `pubspec.yaml`, runs `make ci`, builds the APK
signed with the upload key, and publishes a GitHub release with the APK and
its SHA-256 checksum. It refuses to publish an APK signed with the debug key.

Once, give the upload key to GitHub as repository secrets:

```sh
base64 -w0 ~/.android-keys/boardgame-companion.jks | gh secret set ANDROID_KEYSTORE_BASE64
gh secret set ANDROID_KEYSTORE_PASSWORD   # paste the password from android/key.properties
```

For each release:

1. Raise `version` in `pubspec.yaml`, for example from `0.1.0+1` to
   `0.2.0+2`. Android refuses an update whose build number (after `+`) is not
   higher. Merge it into `main`.
2. Tag that commit and push the tag:

   ```sh
   git switch main && git pull
   git tag v0.2.0
   git push origin v0.2.0
   ```

If the workflow fails, fix the cause, delete the tag (`git push --delete
origin v0.2.0 && git tag -d v0.2.0`) and tag again.

## Share a build by hand

1. Raise `version` in `pubspec.yaml` as above.
2. `flutter build apk --release`
3. Share `build/app/outputs/flutter-apk/app-release.apk`.
