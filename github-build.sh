#!/usr/bin/env bash
# Alchymie – sestavení APK na GitHubu (nic dalšího se lokálně neinstaluje)
#   ./github-build.sh            nahraje projekt, počká na build, stáhne dist/Alchymie.apk
#   ./github-build.sh install    totéž + nainstaluje do telefonu přes adb (pokud je adb k dispozici)
set -euo pipefail
cd "$(dirname "$0")"
echo "Alchymie – GitHub build v5"
REPO="${REPO:-alchymie}"

need() { command -v "$1" >/dev/null 2>&1; }

echo "==> Kontrola git a gh"
if ! need git || ! need gh; then
  if need dnf; then sudo dnf install -y git gh
  elif need apt; then sudo apt update && sudo apt install -y git gh
  else echo "Nainstaluj git a GitHub CLI (gh) a spusť znovu."; exit 1; fi
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "==> Přihlášení ke GitHubu (otevře se prohlížeč)"
  gh auth login --hostname github.com --git-protocol https --web
fi
gh auth setup-git >/dev/null 2>&1 || true
GHU=$(gh api user -q .login)
echo "    přihlášen jako $GHU"

echo "==> Příprava git repozitáře"
NEWGIT=0
if [ ! -d .git ]; then
  git init -q -b main; NEWGIT=1
  # složka rozbalená ze zipu naváže na historii z GitHubu, soubory zůstanou, jak jsou
  if gh repo view "$GHU/$REPO" >/dev/null 2>&1; then
    gh auth setup-git >/dev/null 2>&1 || true
    git remote add origin "https://github.com/$GHU/$REPO.git"
    if [ -n "$(git ls-remote origin refs/heads/main)" ]; then
      git fetch -q origin main || { rm -rf .git; echo "Historii z GitHubu se nepodařilo stáhnout, zkus to znovu."; exit 1; }
      git update-ref refs/heads/main FETCH_HEAD; git reset -q; NEWGIT=0
    fi
  fi
fi
git config user.name  >/dev/null 2>&1 || git config user.name  "$GHU"
git config user.email >/dev/null 2>&1 || git config user.email "$GHU@users.noreply.github.com"
# klíč nikdy do gitu
grep -qx 'keystore/' .gitignore 2>/dev/null || echo 'keystore/' >> .gitignore
git rm -r -q --cached keystore >/dev/null 2>&1 || true
git add -A
CHANGED=1
git commit -q -m "Alchymie $(date '+%Y-%m-%d %H:%M')" >/dev/null || { CHANGED=0; echo "    beze změn, spustím build znovu"; }

if ! gh repo view "$GHU/$REPO" >/dev/null 2>&1; then
  echo "==> Zakládám soukromý repozitář $GHU/$REPO"
  gh repo create "$REPO" --private --source=. --remote=origin
  NEWGIT=1
fi
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/$GHU/$REPO.git"

echo "==> Podpisový klíč"
if gh secret list -R "$GHU/$REPO" 2>/dev/null | grep -q '^ALCHYMIE_KEYSTORE_B64'; then
  echo "    klíč už je na GitHubu uložený"
elif [ -f keystore/keystore.properties ] && [ -f keystore/alchymie-release.jks ]; then
  PW=$(grep '^storePassword=' keystore/keystore.properties | cut -d= -f2-)
  base64 -w0 keystore/alchymie-release.jks | gh secret set ALCHYMIE_KEYSTORE_B64 -R "$GHU/$REPO"
  gh secret set ALCHYMIE_KEYSTORE_PASSWORD -R "$GHU/$REPO" --body "$PW"
  echo "    klíč nahrán do GitHub Secrets"
else
  echo "Chybí složka keystore/ s klíčem a na GitHubu klíč není. Bez něj se release nesestaví."
  exit 1
fi

echo "==> Nahrávám do $GHU/$REPO"
REMOTE_BEFORE=$(git ls-remote origin refs/heads/main 2>/dev/null | cut -f1)
if [ "$NEWGIT" = 1 ]; then
  git push -q -f -u origin HEAD:main   # nová lokální kopie -> přepíše repo
else
  git pull -q --rebase origin main 2>/dev/null || { git rebase --abort 2>/dev/null; echo "Lokální a GitHub verze se rozcházejí, vyřeš ručně (git status)."; exit 1; }
  git push -q -u origin HEAD:main
fi
# nic nového se nenahrálo -> build spustíme ručně
[ "$(git rev-parse HEAD)" = "$REMOTE_BEFORE" ] && CHANGED=0

echo "==> Čekám na spuštění buildu"
COMMIT=$(git rev-parse HEAD)
OLD=$(gh run list -R "$GHU/$REPO" --commit "$COMMIT" --json databaseId -q '[.[].databaseId]|join(",")' 2>/dev/null || true)
if [ "$CHANGED" = 0 ]; then
  gh workflow run build.yml -R "$GHU/$REPO" --ref main
fi
RUN=""
for _ in $(seq 1 40); do
  for id in $(gh run list -R "$GHU/$REPO" --commit "$COMMIT" --limit 5 --json databaseId -q '.[].databaseId' 2>/dev/null); do
    case ",$OLD," in *",$id,"*) ;; *) RUN=$id; break;; esac
  done
  [ -n "$RUN" ] && break
  sleep 3
done
[ -z "$RUN" ] && { echo "Build se nespustil, zkontroluj https://github.com/$GHU/$REPO/actions"; exit 1; }

echo "==> Build běží (obvykle 3–5 minut)"
if ! gh run watch "$RUN" -R "$GHU/$REPO" --exit-status; then
  echo
  echo "Build selhal. Výpis chyby:"
  gh run view "$RUN" -R "$GHU/$REPO" --log-failed | tail -40
  exit 1
fi

echo "==> Stahuji APK"
rm -rf dist && mkdir -p dist
gh run download "$RUN" -R "$GHU/$REPO" -n Alchymie-apk -D dist
REL=$(gh release list -R "$GHU/$REPO" --limit 1 --json tagName -q '.[0].tagName' 2>/dev/null || true)
echo
echo "Hotovo: $(pwd)/dist/Alchymie.apk"
[ -n "$REL" ] && echo "Release: https://github.com/$GHU/$REPO/releases/tag/$REL"
echo "Vždy nejnovější APK: https://github.com/$GHU/$REPO/releases/latest/download/Alchymie.apk"

if [ "${1:-}" = "install" ]; then
  ADB=$(command -v adb || true)
  [ -z "$ADB" ] && [ -x "$HOME/Android/Sdk/platform-tools/adb" ] && ADB="$HOME/Android/Sdk/platform-tools/adb"
  if [ -n "$ADB" ]; then "$ADB" install -r dist/Alchymie.apk
  else echo "adb nenalezen (sudo dnf install android-tools), APK zkopíruj do telefonu ručně."; fi
fi
