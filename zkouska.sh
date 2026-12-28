#!/usr/bin/env bash
# Krátká zkouška v emulátoru: hra se spustí, tlačítko Zpět nejdřív zavře nabídku a teprve pak hru.
P=cz.chromy.alchymie
adb install -r Alchymie.apk >/dev/null || exit 1
adb logcat -c; adb shell am start -W -n $P/.MainActivity >/dev/null
snimek() { adb exec-out screencap -p > s.png; python3 - "$1" <<'S'
import base64, io, sys
from PIL import Image
im = Image.open("s.png").convert("RGB"); im = im.resize((420, im.height * 420 // im.width)); b = io.BytesIO(); im.save(b, "WEBP", quality=70); s = base64.b64encode(b.getvalue()).decode()
for i in range(0, len(s), 8000): print("SNIMEK", sys.argv[1], i // 8000, s[i:i + 8000])
S
}
vpredu() { adb shell dumpsys activity activities | grep -E "(topResumedActivity|mResumedActivity|ResumedActivity)" | grep -q "$P"; }
# první spuštění WebView v emulátoru trvá i desítky sekund; hotovo je, až je na obrazovce víc než prázdné pozadí
barev() { adb exec-out screencap -p > b.png; python3 -c 'from PIL import Image; im=Image.open("b.png").convert("RGB"); w,h=im.size; print(len(set(im.crop((0,h//8,w,h*7//8)).resize((90,150)).getdata())))'; }
N=0; for i in $(seq 30); do N=$(barev); [ "$N" -gt 300 ] && break; sleep 2; done; echo "Obrazovka po $((i * 2)) s, barev $N"; sleep 1; snimek "$1-start"
[ "$N" -gt 300 ] && vpredu || { echo "::error::Hra se nespustila"; PID=$(adb shell pidof $P); adb logcat -d --pid="$PID" | tail -60; adb shell dumpsys webviewupdate | head -8; exit 1; }
read -r W H < <(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+' | tr x ' ')
X=$((W * 897 / 1000)); Y=$((W * 168 / 1000))      # tlačítko Menu; uiautomator kvůli stálým animacím hry nefunguje
adb shell input tap $X $Y; sleep 3; snimek "$1-menu"
adb shell input keyevent 4; sleep 2; vpredu || { echo "::error::Zpět zavřelo hru místo nabídky"; exit 1; }
adb shell input keyevent 4; sleep 3; vpredu && { echo "::error::Zpět hru nezavřelo"; exit 1; }
echo "ZKOUŠKA V POŘÁDKU ($W x $H)"
