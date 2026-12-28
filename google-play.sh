#!/usr/bin/env bash
# Alchymie na Google Play. Postup krok za krokem je v GOOGLE-PLAY.md
#   ./google-play.sh otisk            název balíčku a otisk klíče pro registraci v Play Console
#   ./google-play.sh dukaz "TEXT"     podepsané APK, kterým Googlu dokážeš, že je klíč tvůj
#   ./google-play.sh klic             tvůj klíč zašifrovaný pro Google, aby měla verze z Play stejný podpis
#   ./google-play.sh zaloha           stáhne klíč z GitHubu do složky keystore/ (jednou ho pak ulož i jinam)
#   ./google-play.sh aab              stáhne poslední AAB pro první ruční nahrání
#   ./google-play.sh ucet SOUBOR.json uloží přístup pro automatické odesílání
#   ./google-play.sh vydej [test|interni|produkce]   GitHub i Google Play jedním příkazem
#   ./google-play.sh vypni            dál vydávat jen na GitHub
set -euo pipefail
cd "$(dirname "$0")"
REPO="krovak1/alchymie"; BALICEK="cz.chromy.alchymie"; KS="keystore/alchymie-release.jks"
die() { echo; echo "✘ $*"; exit 1; }
gh_() { command -v gh >/dev/null || die "Chybí GitHub CLI. Fedora: sudo dnf install gh, Windows: winget install GitHub.cli"; gh auth status >/dev/null 2>&1 || gh auth login -w -p https; }
# pomocné běhy fungují i dřív, než se větev google-play sloučí do main
vetev() { gh api "repos/$REPO/contents/google-play.sh?ref=main" >/dev/null 2>&1 && echo main || echo google-play; }
OTISK="A2:E4:A2:61:9F:4D:0F:AF:FF:50:F7:72:14:24:17:62:72:16:7A:D9:0C:E9:92:E4:DE:62:49:70:4C:EB:59:68"
# spusť PARAMETR HODNOTA ARTEFAKT SLOŽKA: pomocný běh na GitHubu a stažení výsledku
spust() {
  gh_; local OLD ID; OLD=$(beh workflow_dispatch); gh workflow run build.yml -R "$REPO" --ref "$(vetev)" -f "$1=$2" >/dev/null
  ID=$OLD; for _ in $(seq 30); do sleep 3; ID=$(beh workflow_dispatch); [ "$ID" != "$OLD" ] && break; done
  [ "$ID" != "$OLD" ] || die "Běh se nespustil: https://github.com/$REPO/actions"
  echo "GitHub pracuje, trvá to pár minut…"; gh run watch "$ID" -R "$REPO" --exit-status --interval 10 >/dev/null || die "Selhalo: https://github.com/$REPO/actions/runs/$ID"
  rm -rf "$4"; gh run download "$ID" -R "$REPO" -n "$3" -D "$4"
}
beh() { gh run list -R "$REPO" --workflow build.yml --event "$1" -L 1 --json databaseId --jq '.[0].databaseId // 0'; }

case "${1:-}" in
  otisk)
    echo "Balíček:  $BALICEK"; echo "SHA-256:  $OTISK" ;;
  dukaz)
    [ -n "${2:-}" ] || die 'Chybí text z Play Console: ./google-play.sh dukaz "TEXT"'
    spust dukaz "$2" dukaz-klice dist/dukaz
    echo "✔ Nahraj v Play Console: $(pwd)/dist/dukaz/Alchymie-dukaz-klice.apk" ;;
  klic)
    PEM=$(ls -t "$HOME"/Downloads/encryption_public_key*.pem "$HOME"/Stažené/encryption_public_key*.pem ./encryption_public_key*.pem 2>/dev/null | head -1 || true)
    [ -n "$PEM" ] || die "V Play Console u podpisu aplikace zvol nahrání klíče z Java keystore a stáhni encryption_public_key.pem do Stažených."
    spust pem "$(tr -d '\r' < "$PEM")" klic dist/klic
    echo "✔ Nahraj v Play Console: $(pwd)/dist/klic/klic-pro-google-play.zip" ;;
  zaloha)
    [ ! -f "$KS" ] || die "Klíč už v této složce je: $(pwd)/keystore"
    command -v openssl >/dev/null || die "Chybí openssl."
    T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
    MSYS_NO_PATHCONV=1 openssl req -x509 -newkey rsa:3072 -nodes -keyout "$T/k.pem" -out "$T/c.pem" -days 2 -subj "/CN=zaloha" 2>/dev/null
    spust zaloha "$(base64 < "$T/c.pem" | tr -d '\r\n')" klic "$T/ven"
    mkdir -p keystore; chmod 700 keystore; openssl cms -decrypt -binary -inform DER -in "$T/ven/zaloha.cms" -inkey "$T/k.pem" -out "$T/z.tar"; tar -xf "$T/z.tar" -C keystore
    [ -s "$KS" ] || die "Záloha se nepovedla."
    echo "✔ Klíč i heslo jsou v $(pwd)/keystore. Zkopíruj tu složku ještě na flashku nebo do cloudu a nikomu ji neposílej." ;;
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
  *) sed -n '2,11p' "$0" | sed 's/^# \?//' ;;
esac
