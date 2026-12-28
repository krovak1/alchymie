#!/usr/bin/env bash
set -euo pipefail
# číslo verze podle posledního vydání na GitHubu, ať je na obou místech stejné
T=$(gh release view --repo "$GITHUB_REPOSITORY" --json tagName -q .tagName); export GITHUB_RUN_NUMBER="${T##*.}"
cd .
chmod +x gradlew; ./gradlew --no-daemon bundleRelease
cp app/build/outputs/bundle/release/app-release.aab "$GITHUB_WORKSPACE/vystup-play/app.aab"
