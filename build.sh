#!/bin/sh
# Builds dist/rodin_volte_vowifi_<version>.zip. Needs a JDK, zip and the Android SDK (platform 33+, build-tools).
set -eu
cd "$(dirname "$0")"
SDK=${ANDROID_HOME:-$HOME/Android/Sdk}
JAR=${ANDROID_JAR:-$SDK/platforms/android-33/android.jar}
D8=${D8:-$(ls -d "$SDK"/build-tools/*/d8 | sort -V | tail -n 1)}
V=$(sed -n 's/^version=//p' module/module.prop)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
javac --release 8 -Xlint:-options -cp "$JAR" -d "$T" src/CcOverride.java
"$D8" --release --min-api 33 --lib "$JAR" --output "$T" "$T/CcOverride.class"
cp "$T/classes.dex" module/ccoverride.dex
mkdir -p dist
OUT=$PWD/dist/rodin_volte_vowifi_$V.zip
rm -f "$OUT"
(cd module && zip -qX "$OUT" *)
echo "$OUT"
