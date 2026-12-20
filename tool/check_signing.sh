#!/usr/bin/env bash
# Checks that a release build never falls back to the debug key when a
# signing file is given but incomplete. Leaves android/key.properties alone.
set -euo pipefail

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

expect_failure() { # <case> <signing file> <expected message>
  if KEY_PROPERTIES="$2" flutter build apk --release > "$dir/log" 2>&1; then
    echo "FAIL: $1: the release build succeeded"
    exit 1
  fi
  if ! grep -q "$3" "$dir/log"; then
    cat "$dir/log"
    echo "FAIL: $1: expected \"$3\""
    exit 1
  fi
  echo "ok: $1"
}

printf '# nothing yet\n' > "$dir/empty.properties"
printf 'storeFile=/tmp/x.jks\nkeyAlias=upload\n' > "$dir/incomplete.properties"

expect_failure 'empty signing file' "$dir/empty.properties" \
  'is missing storeFile, storePassword, keyAlias, keyPassword'
expect_failure 'incomplete signing file' "$dir/incomplete.properties" \
  'is missing storePassword, keyPassword'
expect_failure 'missing signing file' "$dir/nowhere.properties" \
  'does not exist'
