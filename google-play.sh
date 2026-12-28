#!/usr/bin/env bash
# Alchymie na Google Play. Postup krok za krokem je v GOOGLE-PLAY.md
#   ./google-play.sh otisk            název balíčku a otisk klíče pro registraci v Play Console
#   ./google-play.sh dukaz "TEXT"     podepsané APK, kterým Googlu dokážeš, že je klíč tvůj
#   ./google-play.sh klic             tvůj klíč zašifrovaný pro Google, aby měla verze z Play stejný podpis
#   ./google-play.sh aab              stáhne poslední AAB pro první ruční nahrání
#   ./google-play.sh ucet SOUBOR.json uloží přístup pro automatické odesílání
#   ./google-play.sh vydej [test|interni|produkce]   GitHub i Google Play jedním příkazem
#   ./google-play.sh vypni            dál vydávat jen na GitHub
set -euo pipefail
cd "$(dirname "$0")"
REPO="krovak1/alchymie"; BALICEK="cz.chromy.alchymie"; KS="keystore/alchymie-release.jks"
die() { echo; echo "✘ $*"; exit 1; }
heslo() { [ -f "$KS" ] && [ -f keystore/keystore.properties ] || die "Chybí složka keystore/ s klíčem. Zkopíruj ji sem ze zálohy."; grep '^storePassword=' keystore/keystore.properties | cut -d= -f2- | tr -d '\r'; }
alias_() { grep '^keyAlias=' keystore/keystore.properties | cut -d= -f2- | tr -d '\r' || true; }
java_() { command -v "$1" || { for d in "${JAVA_HOME:-/x}" "$HOME"/.cache/alchymie/jdk-21 /usr/lib/jvm/*; do [ -x "$d/bin/$1" ] && { echo "$d/bin/$1"; return; }; done; die "Chybí Java. Spusť jednou ./build.sh, ten ji stáhne."; }; }
gh_() { command -v gh >/dev/null || die "Chybí GitHub CLI. Fedora: sudo dnf install gh, Windows: winget install GitHub.cli"; gh auth status >/dev/null 2>&1 || gh auth login -w -p https; }
beh() { gh run list -R "$REPO" --workflow build.yml --event "$1" -L 1 --json databaseId --jq '.[0].databaseId // 0'; }

case "${1:-}" in
  otisk)
    P=$(heslo); echo "Balíček:  $BALICEK"
    echo "SHA-256:  $(LC_ALL=C "$(java_ keytool)" -list -v -keystore "$KS" -storepass "$P" | grep -m1 'SHA256:' | sed 's/.*SHA256: *//')" ;;
  dukaz)
    [ -n "${2:-}" ] || die 'Chybí text z Play Console: ./google-play.sh dukaz "TEXT"'
    gh_; OLD=$(beh workflow_dispatch); gh workflow run build.yml -R "$REPO" --ref main -f dukaz="$2"
    ID=$OLD; for _ in $(seq 30); do sleep 3; ID=$(beh workflow_dispatch); [ "$ID" != "$OLD" ] && break; done
    [ "$ID" != "$OLD" ] || die "Běh se nespustil: https://github.com/$REPO/actions"
    echo "Sestavuji, trvá to pár minut…"; gh run watch "$ID" -R "$REPO" --exit-status --interval 10 >/dev/null || die "Selhalo: https://github.com/$REPO/actions/runs/$ID"
    rm -rf dist/dukaz; gh run download "$ID" -R "$REPO" -n dukaz-klice -D dist/dukaz
    echo "✔ Nahraj v Play Console: $(pwd)/dist/dukaz/Alchymie-dukaz-klice.apk" ;;
  klic)
    P=$(heslo); A=$(alias_); A=${A:-alchymie}
    najdi() { ls -t "$HOME"/Downloads/$1 "$HOME"/Stažené/$1 "$HOME"/Plocha/$1 "$HOME"/Desktop/$1 ./$1 2>/dev/null | head -1 || true; }
    JAR=$(najdi 'pepk*.jar'); PEM=$(najdi 'encryption_public_key*.pem')
    [ -n "$JAR" ] && [ -n "$PEM" ] || die "V Play Console u podpisu aplikace zvol nahrání klíče z Java keystore a stáhni pepk.jar a encryption_public_key.pem do Stažených."
    mkdir -p dist; rm -f dist/klic-pro-google-play.zip
    "$(java_ java)" -jar "$JAR" --keystore="$KS" --alias="$A" --output=dist/klic-pro-google-play.zip --include-cert --rsa-aes-encryption --encryption-key-path="$PEM" --keystore-pass="$P" --key-pass="$P"
    echo "✔ Nahraj v Play Console: $(pwd)/dist/klic-pro-google-play.zip" ;;
  aab)
    gh_; ID=$(gh run list -R "$REPO" --workflow build.yml --branch main --event push --status success -L 1 --json databaseId --jq '.[0].databaseId // empty'); [ -n "$ID" ] || die "Na větvi main ještě není sestavení."
    rm -rf dist/aab; gh run download "$ID" -R "$REPO" -n Alchymie-aab -D dist/aab; echo "✔ $(pwd)/dist/aab/Alchymie.aab" ;;
  ucet)
    [ -s "${2:-}" ] || die "Napiš cestu k souboru JSON: ./google-play.sh ucet ~/Stažené/neco.json"
    grep -q '"service_account"' "$2" || die "Tohle není klíč servisního účtu."
    gh_; gh secret set PLAY_SERVICE_ACCOUNT -R "$REPO" < "$2"; echo "✔ Uloženo do tajných proměnných GitHubu. Soubor $2 teď ulož do zálohy mimo projekt." ;;
  vydej)
    case "${2:-test}" in test) T=alpha;; interni) T=internal;; produkce) T=production;; *) die "Kam? test, interni, nebo produkce";; esac
    gh_; gh secret list -R "$REPO" | grep -q '^PLAY_SERVICE_ACCOUNT' || die "Nejdřív: ./google-play.sh ucet soubor.json"
    if [ "$T" = production ]; then read -rp "Opravdu všem uživatelům Google Play? (ano/ne) " x; [ "$x" = ano ] || die "Zrušeno."; fi
    gh variable set PLAY_TRACK -R "$REPO" -b "$T"; exec bash ./github-build.sh ;;
  vypni) gh_; gh variable delete PLAY_TRACK -R "$REPO" 2>/dev/null || true; echo "✔ Další verze půjdou jen na GitHub." ;;
  *) sed -n '2,10p' "$0" | sed 's/^# \?//' ;;
esac
