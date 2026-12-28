# Alchymie na Google Play

Podpis je všude stejný, takže verze z GitHubu, AppForge i Google Play se navzájem aktualizují. Podmínkou je krok 3.

## Jednou na začátku

**0. Záloha klíče:** `./google-play.sh zaloha` stáhne klíč do složky `keystore/`. Zkopíruj ji ještě jinam. GitHub tajné hodnoty zpátky neukáže, takže bez zálohy je klíč jen na jednom místě.

**1. Registrace balíčku** (ověření vývojáře, stačí i pro GitHub a AppForge)
`./google-play.sh otisk` vypíše balíček a otisk. V Play Console otevři Android developer verification → Package names → Register package name. Když Google chce důkaz klíče, zkopíruj jeho text a spusť `./google-play.sh dukaz "TEXT"`.

**2. Založení aplikace**
Play Console → Create app: název Alchymie, čeština, hra, zdarma.

**3. Podpis: udělej to dřív, než nahraješ první AAB**
V nastavení Play App Signing zvol nahrání vlastního klíče z Java keystore (Export and upload a key from Java keystore). Stáhni `encryption_public_key.pem` do Stažených, spusť `./google-play.sh klic` a nahraj vzniklý zip. Klíč na počítači mít nemusíš, vezme se z tajných proměnných GitHubu a ven jde jen zašifrovaný pro Google. Kdyby Google vytvořil nový klíč, verze z Play a z GitHubu by se navzájem nepřepsaly.
Kontrola: otisk „App signing key certificate“ v konzoli musí být stejný jako z příkazu `otisk`.

**4. Dotazníky** (App content). Návrh odpovědí, zkontroluj je, prohlášení podáváš ty:

| Otázka | Odpověď | Proč |
|---|---|---|
| Zásady soukromí | https://github.com/krovak1/alchymie/blob/main/SOUKROMI.md |  |
| Přístup k aplikaci | vše dostupné bez přihlášení | |
| Reklamy | ne | |
| Cílová skupina | 13 a více let | u mladších platí přísnější pravidla pro rodiny a ve hře je pivo, víno a slivovice |
| Bezpečnost údajů | nesbírá ani nesdílí žádné údaje | hra nemá ani oprávnění k internetu |
| Reklamní ID | ne | |
| Zpravodajství, zdraví, finance, státní správa | ne | |

Hodnocení obsahu (IARC): hra. Pravdivě uveď **zmínky o alkoholu** (Pivo, Víno, Slivovice, Hospoda) a **mírně strašidelné motivy** (Smrt, Upír, Duch, Čert). Násilí, sex, vulgarity, hazard, nákupy a komunikace mezi hráči: ne.

**5. První AAB ručně**
`./google-play.sh aab` ho stáhne. Nahraj ho do uzavřeného testu (Closed testing). Texty, ikona, banner a snímky jsou ve `fastlane/metadata/android/cs-CZ`, při dalších verzích se nahrají samy.

**6. Přístup pro automatické odesílání**
V Google Cloud založ projekt, zapni Google Play Android Developer API, vytvoř servisní účet a jeho klíč JSON. V Play Console → Users and permissions ho pozvi jen k Alchymii, s právy na vydávání a úpravu stránky v obchodě. Pak `./google-play.sh ucet soubor.json`. Soubor nikdy nedávej do projektu.

**7. Test:** aspoň 12 lidí, 14 dní v kuse. Potom v konzoli požádej o přístup do produkce.

## Každá další verze

    ./google-play.sh vydej             # GitHub + uzavřený test
    ./google-play.sh vydej produkce    # GitHub + všichni na Google Play

Na Windows `google-play.bat vydej`. Číslo verze roste samo. Google může verzi před zveřejněním ještě kontrolovat.
Dokud aplikace nemá první schválené vydání, Play přijímá jen koncepty: `gh variable set PLAY_STATUS -R krovak1/alchymie -b draft` (potom `gh variable delete PLAY_STATUS -R krovak1/alchymie`).
