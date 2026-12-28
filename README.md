# Alchymie

Verze balíčku: v5 (skripty to vypíšou na prvním řádku).

Česká hra na kombinování prvků ve stylu staré Alchemy. Začínáš se čtyřmi živly
(voda, oheň, země, vzduch) a jejich mícháním objevuješ dalších 210 prvků
(224 receptů). Cílem je kámen mudrců, ale objevit můžeš všechno.

- Klepni na dva prvky a smíchají se v kotlíku.
- 💡 dá nápovědu (nejdřív jen jednu přísadu, pak můžeš prozradit celý recept).
- Vybledlé prvky už nemají žádnou neobjevenou kombinaci.
- Postup se ukládá automaticky, bez reklam, bez internetu.
- Tlačítko Zpět nejdřív zavře dialog / vyprázdní kotlík.

## Sestavení APK

**Linux (Fedora):**

```bash
./build.sh            # -> dist/Alchymie.apk
./build.sh install    # sestaví a rovnou nainstaluje přes USB (adb)
```

**Windows:**

```bat
build.bat
build.bat install
```

Potřeba je jen JDK 17+ (`sudo dnf install java-21-openjdk-devel`).
Android SDK si skript při prvním spuštění sám stáhne do `~/Android/Sdk`
(nebo použije `ANDROID_HOME`). První build trvá pár minut, další jsou rychlé.

**Přes GitHub (bez Android SDK a Javy):**

```bash
./github-build.sh            # Linux
github-build.bat             :: Windows
./github-build.sh install    # + instalace do telefonu přes adb
```

Skript doinstaluje `git` a `gh`, přihlásí tě ke GitHubu (prohlížeč),
založí soukromý repozitář `alchymie`, nahraje projekt, počká na build
a stáhne `dist/Alchymie.apk`. Každý build zároveň vytvoří GitHub release
(`v1.0.N`) s přiloženým `Alchymie.apk`. Při dalším spuštění jen nahraje změny
a sestaví znovu. Jiný název repa: `REPO=jmeno ./github-build.sh`.

## Instalace do telefonu

Zkopíruj `Alchymie.apk` do telefonu a otevři ho. Android se zeptá na povolení
instalace z neznámých zdrojů (pro správce souborů / prohlížeč), to povol.
APK je podepsané vlastním klíčem. Play Protect může u nové verze zobrazit upozornění.

## Úpravy hry

Celá hra je v `app/src/main/assets/index.html`. Recepty jsou v bloku `RAW`
na začátku skriptu, jeden prvek na řádek:

```
Název|ikona|Přísada+Přísada;Jiná+Přísada
```

Hru můžeš vyzkoušet i v prohlížeči na PC – stačí otevřít `index.html`.

## Podpisový klíč

APK se podepisuje vlastním release klíčem `keystore/alchymie-release.jks`
(heslo v `keystore/keystore.properties`). Složka `keystore/` je v `.gitignore`,
do repozitáře se nikdy nenahraje. `github-build.sh` ji při prvním spuštění
nahraje do GitHub Secrets (`ALCHYMIE_KEYSTORE_B64`, `ALCHYMIE_KEYSTORE_PASSWORD`).

**Klíč si zálohuj** (pCloud, flashka). Když ho ztratíš, novou verzi aplikace
už nepůjde nainstalovat přes starou – jen odinstalovat a začít znovu.

## Google Play

Postup a příkazy jsou v [GOOGLE-PLAY.md](GOOGLE-PLAY.md), zásady soukromí v [SOUKROMI.md](SOUKROMI.md).
