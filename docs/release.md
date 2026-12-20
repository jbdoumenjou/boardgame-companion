# Release builds

Release APKs are signed with an **upload key**. Android only installs an
update signed with the same key as the installed app: lose the key, and
everyone has to uninstall the app, losing its data, before installing a new
version.

The key never goes into git. It lives in three places:

| Where | What | Used by |
| --- | --- | --- |
| `~/.android-keys/boardgame-companion.jks` and `android/key.properties` | The keystore and its password | Builds on your machine |
| Your backup (password manager, encrypted storage) | Both of the above | Restoring them |
| GitHub repository secrets | Both of the above | The release workflow |

## Set up a machine

1. Restore the keystore from your backup to
   `~/.android-keys/boardgame-companion.jks`.
2. Create `android/key.properties` (ignored by git):

   ```properties
   storeFile=/home/<you>/.android-keys/boardgame-companion.jks
   storePassword=<password>
   keyAlias=upload
   keyPassword=<password>
   ```

Without this file, release builds fall back to the debug key, which cannot
update an APK you shared. If the file exists, it must hold all four values:
otherwise the build fails, rather than silently using the debug key.
`KEY_PROPERTIES=/path/to/file` points the build to another file.

## GitHub secrets

### What and why

The [release workflow](../.github/workflows/release.yml) runs on GitHub, not
on your machine, so it needs its own copy of the key to sign the APK. It reads
two repository secrets:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | The keystore file as text: secrets only hold text, so the file is base64-encoded. |
| `ANDROID_KEYSTORE_PASSWORD` | The `storePassword` from `android/key.properties`. The key uses the same password. |

The names must match exactly. Without both secrets, the workflow fails
before building and publishes nothing.

### Set them

From the repository folder, with the keystore and `android/key.properties` on
your machine. Nothing is printed and no file is written:

```sh
base64 -w0 ~/.android-keys/boardgame-companion.jks | gh secret set ANDROID_KEYSTORE_BASE64
grep '^storePassword=' android/key.properties | cut -d= -f2- | gh secret set ANDROID_KEYSTORE_PASSWORD
gh secret list   # both names, with a date; values are never shown
```

`gh` picks the repository from the folder's git remote and confirms it:
`Set Actions secret … for <owner>/<repo>`. On the website they are under
**Settings → Secrets and variables → Actions**.

### Update them

Secrets cannot be read back, only replaced: running the same commands again
overwrites them. Update both whenever the key changes:

- **The secrets were deleted or the repository moved:** set them again from
  your machine.
- **The key leaked** (the keystore and its password, together): create a new
  key, then put it everywhere:

  ```sh
  keytool -genkeypair -keystore ~/.android-keys/boardgame-companion.jks \
    -storetype PKCS12 -alias upload -keyalg RSA -keysize 4096 \
    -validity 10000 -dname "CN=Boardgame Companion"
  ```

  Then update `android/key.properties`, your backup and both secrets. Apps
  signed with the old key cannot update to the new one: everyone uninstalls
  once and installs the next release.

### What it means

- GitHub encrypts secrets, masks them in logs, and gives them only to
  workflows that run in this repository. Workflows triggered by pull requests
  from forks never get them.
- Anyone with write access to the repository could change a workflow to use
  the key: only give write access to people you trust with it.
- Whoever holds the key and its password can publish APKs that installed
  copies accept as updates. If it leaks, replace it as above.
- GitHub never gives the key back: keep your own backup.

## Publish a release

Pushing a tag `vX.Y.Z` runs the release workflow: it checks that the tag
matches `version` in `pubspec.yaml`, runs `make ci`, builds the APK signed
with the upload key from the secrets, and publishes a GitHub release with the
APK and its SHA-256 checksum. It refuses to publish an APK signed with the
debug key.

1. Raise `version` in `pubspec.yaml`, for example from `0.1.0+1` to
   `0.2.0+2`, and merge it into `main`. Android refuses an update with a
   lower build number (after `+`); a higher one also tells versions apart.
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
