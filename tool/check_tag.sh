#!/usr/bin/env bash
# Checks that a release tag such as v0.2.0 matches `version` in
# pubspec.yaml, so a mistaken tag publishes neither the APK nor the site.
# Usage: tool/check_tag.sh <tag>
set -euo pipefail

version=$(sed -n 's/^version: *\([^+]*\)+.*/\1/p' pubspec.yaml)
if [ "$1" != "v$version" ]; then
  echo "::error::Tag $1 does not match version $version in pubspec.yaml"
  exit 1
fi
