#!/usr/bin/env bash
# Krátká zkouška v emulátoru: hra se spustí, tlačítko Zpět nejdřív zavře nabídku a teprve pak hru.
P=cz.chromy.alchymie
adb install -r Alchymie.apk >/dev/null || exit 1
adb logcat -c; adb shell am start -W -n $P/.MainActivity >/dev/null; sleep 10
snimek() { adb exec-out screencap -p > s.png; python3 - "$1" <<'S'
import base64, io, sys
from PIL import Image
im = Image.open("s.png").convert("RGB"); im = im.resize((420, im.height * 420 // im.width)); b = io.BytesIO(); im.save(b, "WEBP", quality=70); s = base64.b64encode(b.getvalue()).decode()
for i in range(0, len(s), 8000): print("SNIMEK", sys.argv[1], i // 8000, s[i:i + 8000])
S
}
vpredu() { adb shell dumpsys activity activities | grep -E "(topResumedActivity|mResumedActivity|ResumedActivity)" | grep -q "$P"; }
snimek "$1-start"; vpredu || { echo "::error::Hra se nespustila"; adb logcat -d | grep -A 20 "FATAL EXCEPTION"; exit 1; }
read -r W H < <(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+' | tr x ' ')
adb shell uiautomator dump /sdcard/u.xml >/dev/null; XY=$(adb shell cat /sdcard/u.xml | tr '>' '\n' | grep -E '(text|content-desc)="Menu"' | grep -oE 'bounds="[^"]+"' | grep -oE '[0-9]+' | tr '\n' ' ')
set -- $1 $XY; [ -n "${5:-}" ] || { echo "::error::Nenalezeno tlačítko Menu"; exit 1; }
adb shell input tap $((($2 + $4) / 2)) $((($3 + $5) / 2)); sleep 2; snimek "$1-menu"
adb shell input keyevent 4; sleep 2; vpredu || { echo "::error::Zpět zavřelo hru místo nabídky"; exit 1; }
adb shell input keyevent 4; sleep 3; vpredu && { echo "::error::Zpět hru nezavřelo"; exit 1; }
echo "ZKOUŠKA V POŘÁDKU ($W x $H)"
