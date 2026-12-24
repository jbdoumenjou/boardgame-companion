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
your machine. Both values are read from `android/key.properties`, so the
secrets always match your local setup. Nothing is printed and no file is
written:

```sh
base64 -w0 "$(sed -n 's/^storeFile=//p' android/key.properties)" | gh secret set ANDROID_KEYSTORE_BASE64
sed -n 's/^storePassword=//p' android/key.properties | gh secret set ANDROID_KEYSTORE_PASSWORD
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
- **The key leaked** (the keystore and its password, together): replace it
  with a new key, in a new file, with a new password.
  1. Create it; `keytool` asks for the new password:

     ```sh
     keytool -genkeypair -keystore ~/.android-keys/boardgame-companion-2.jks \
       -storetype PKCS12 -alias upload -keyalg RSA -keysize 4096 \
       -validity 10000 -dname "CN=Boardgame Companion"
     ```

  2. Print its fingerprint, in the form the release workflow uses:

     ```sh
     keytool -list -v -keystore ~/.android-keys/boardgame-companion-2.jks -alias upload \
       | sed -n 's/.*SHA256: //p' | tr -d : | tr A-F a-f
     ```

  3. Point `storeFile`, `storePassword` and `keyPassword` in
     `android/key.properties` to the new file and password.
  4. Replace `UPLOAD_CERT_SHA256` in
     [release.yml](../.github/workflows/release.yml) and the fingerprint under
     [Check a downloaded APK](#check-a-downloaded-apk) with the new
     fingerprint, and merge that change.
  5. Set both secrets again with the commands above, and back up the new file
     and password.
  6. Delete the old keystore.

  Apps signed with the old key cannot update to the new one: everyone
  uninstalls once and installs the next release.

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
matches `version` in `pubspec.yaml`, runs the formatting, analyzer and
tests, builds the APK signed with the upload key from the secrets, and
publishes a GitHub release with the APK and its SHA-256 checksum. It refuses
to publish an APK signed by any other key than the one whose fingerprint is
`UPLOAD_CERT_SHA256` in the workflow: the debug key, or a wrong keystore
uploaded by mistake.

The signing check (`make check-signing`, about two minutes of Gradle start)
runs only when CI has not already passed on `main` for the tagged commit:
tagging right after a merge, before CI ends, still runs it. Waiting for CI to
pass before tagging makes the release faster.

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

The same tag publishes the web version to GitHub Pages
(`.github/workflows/pages.yml`, built by `make web`). Pull requests only
build it. Once, an admin must pick **Settings → Pages → Source: GitHub
Actions**, then in **Settings → Environments → github-pages**, add the tag
rule `v*` next to `main` (GitHub allows only `main` there at first).
**Actions → Web app → Run workflow** publishes `main` or a later tag again
by hand.

## Share a build by hand

1. Raise `version` in `pubspec.yaml` as above.
2. `flutter build apk --release`
3. Share `build/app/outputs/flutter-apk/app-release.apk`.

## Check a downloaded APK

Release APKs are signed by the certificate with this SHA-256 fingerprint:

```text
3b0aae7c24aa60efc27489c9e69c2155a6f38f613afb0a10527dff14ca89f54a
```

Check an APK with the Android SDK build tools:

```sh
apksigner verify --print-certs boardgame-companion-0.2.0.apk | grep SHA-256
```
