#!/usr/bin/env bash
# Runs the Android side's unit tests (android/app/src/test) with the JDK
# Flutter builds with, when one is set in `flutter config --jdk-dir`.
set -euo pipefail

jdk=$(flutter config --machine 2>/dev/null | sed -n 's/.*"jdk-dir": "\(.*\)".*/\1/p')
if [ -n "$jdk" ]; then export JAVA_HOME="$jdk"; fi
cd "$(dirname "$0")/.."
# Gradle's wrapper is not in git: Flutter writes it on the first build.
if [ ! -x android/gradlew ]; then flutter build apk --config-only > /dev/null; fi
cd android
./gradlew -q :app:testDebugUnitTest
echo "ok: Android unit tests"
