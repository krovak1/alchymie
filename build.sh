#!/usr/bin/env bash
# Alchymie – sestavení APK na Linuxu
#   ./build.sh            sestaví dist/Alchymie.apk
#   ./build.sh install    sestaví a nainstaluje do telefonu přes adb (USB ladění)
set -euo pipefail
cd "$(dirname "$0")"
echo "Alchymie – lokální build v4"

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
CMDLINE_ZIP="commandlinetools-linux-11076708_latest.zip"

echo "==> Hledám JDK 17–24 (Gradle 8 neumí běžet na Javě 25+)"
jver() { "$1/bin/java" -version 2>&1 | awk -F'"' '/version/{print $2}' | cut -d. -f1; }
okj() { [ -x "$1/bin/javac" ] && v=$(jver "$1") && [ "$v" -ge 17 ] && [ "$v" -le 24 ]; }
JH=""
if [ -n "${JAVA_HOME:-}" ] && okj "$JAVA_HOME"; then JH="$JAVA_HOME"; fi
if [ -z "$JH" ]; then
  for d in /usr/lib/jvm/java-21-openjdk* /usr/lib/jvm/java-17-openjdk* /usr/lib/jvm/temurin-21* /usr/lib/jvm/*; do
    [ -d "$d" ] && okj "$d" && { JH="$d"; break; }
  done
fi
if [ -z "$JH" ]; then
  # Fedora 44 už JDK 21 v repozitářích nemá -> stáhnu přenosné Temurin JDK 21 (bez sudo, nic se neinstaluje do systému)
  JDIR="$HOME/.cache/alchymie/jdk-21"
  if ! okj "$JDIR"; then
    case "$(uname -m)" in aarch64|arm64) ARCH=aarch64;; *) ARCH=x64;; esac
    echo "Nenašel jsem JDK 17–24, stahuji přenosné JDK 21 (Temurin) do $JDIR"
    TMP=$(mktemp -d)
    curl -fL -o "$TMP/jdk.tar.gz" "https://api.adoptium.net/v3/binary/latest/21/ga/linux/$ARCH/jdk/hotspot/normal/eclipse"
    rm -rf "$JDIR"; mkdir -p "$JDIR"
    tar -xzf "$TMP/jdk.tar.gz" -C "$JDIR" --strip-components=1
    rm -rf "$TMP"
  fi
  okj "$JDIR" && JH="$JDIR"
  [ -z "$JH" ] && { echo "Nepodařilo se připravit JDK 21."; exit 1; }
fi
export JAVA_HOME="$JH"; export PATH="$JH/bin:$PATH"
echo "    používám $JH (Java $(jver "$JH"))"

SDKM="$SDK/cmdline-tools/latest/bin/sdkmanager"
if [ ! -x "$SDKM" ]; then
  echo "==> Android SDK nenalezeno, stahuji command-line tools do $SDK"
  mkdir -p "$SDK/cmdline-tools"
  TMP=$(mktemp -d)
  curl -fL -o "$TMP/$CMDLINE_ZIP" "https://dl.google.com/android/repository/$CMDLINE_ZIP"
  unzip -q "$TMP/$CMDLINE_ZIP" -d "$TMP"
  rm -rf "$SDK/cmdline-tools/latest"
  mv "$TMP/cmdline-tools" "$SDK/cmdline-tools/latest"
  rm -rf "$TMP"
fi

echo "==> Instaluji SDK platformu 34 a build-tools (jen poprvé)"
yes | "$SDKM" --sdk_root="$SDK" --licenses >/dev/null || true
"$SDKM" --sdk_root="$SDK" "platforms;android-34" "build-tools;34.0.0" "platform-tools" >/dev/null

echo "sdk.dir=$SDK" > local.properties
chmod +x gradlew

echo "==> Sestavuji APK"
./gradlew --no-daemon assembleRelease

mkdir -p dist
cp app/build/outputs/apk/release/app-release.apk dist/Alchymie.apk
echo
echo "Hotovo: $(pwd)/dist/Alchymie.apk"

if [ "${1:-}" = "install" ]; then
  echo "==> Instaluji do telefonu"
  "$SDK/platform-tools/adb" install -r dist/Alchymie.apk
fi
