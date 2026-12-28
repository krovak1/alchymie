@echo off
rem Alchymie - sestaveni APK na GitHubu
rem   github-build.bat            nahraje projekt, pocka na build, stahne dist\Alchymie.apk
rem   github-build.bat install    totez + instalace do telefonu pres adb
setlocal EnableDelayedExpansion
cd /d "%~dp0"
echo Alchymie - GitHub build v5
if not defined REPO set "REPO=alchymie"

echo ==^> Kontrola git a gh
where git >nul 2>&1 || winget install -e --id Git.Git
where gh  >nul 2>&1 || winget install -e --id GitHub.cli
where gh  >nul 2>&1 || ( echo Po instalaci zavri a znovu otevri okno a spust skript znovu. & exit /b 1 )

gh auth status >nul 2>&1
if errorlevel 1 (
  echo ==^> Prihlaseni ke GitHubu
  gh auth login --hostname github.com --git-protocol https --web
)
gh auth setup-git >nul 2>&1
for /f "delims=" %%u in ('gh api user -q .login') do set "GHU=%%u"
echo     prihlasen jako %GHU%

echo ==^> Priprava git repozitare
set "NEWGIT=0"
if not exist .git (
  git init -q -b main
  set "NEWGIT=1"
  rem slozka rozbalena ze zipu navaze na historii z GitHubu, soubory zustanou, jak jsou
  gh repo view "%GHU%/%REPO%" >nul 2>&1
  if not errorlevel 1 (
    git remote add origin "https://github.com/%GHU%/%REPO%.git"
    git fetch -q origin main
    if errorlevel 1 ( rmdir /s /q .git & echo Historii z GitHubu se nepodarilo stahnout, zkus to znovu. & exit /b 1 )
    git update-ref refs/heads/main FETCH_HEAD
    git reset -q
    set "NEWGIT=0"
  )
)
git config user.name  >nul 2>&1 || git config user.name "%GHU%"
git config user.email >nul 2>&1 || git config user.email "%GHU%@users.noreply.github.com"
rem klic nikdy do gitu
findstr /x /c:"keystore/" .gitignore >nul 2>&1 || echo keystore/>> .gitignore
git rm -r -q --cached keystore >nul 2>&1
git add -A
set "CHANGED=1"
git commit -q -m "Alchymie %DATE% %TIME%" >nul || ( set "CHANGED=0" & echo     beze zmen, spustim build znovu )

gh repo view "%GHU%/%REPO%" >nul 2>&1
if errorlevel 1 (
  echo ==^> Zakladam soukromy repozitar %GHU%/%REPO%
  gh repo create "%REPO%" --private --source=. --remote=origin
  set "NEWGIT=1"
)
git remote get-url origin >nul 2>&1 || git remote add origin "https://github.com/%GHU%/%REPO%.git"

echo ==^> Podpisovy klic
set "HASKEY=0"
gh secret list -R "%GHU%/%REPO%" 2>nul | findstr /b "ALCHYMIE_KEYSTORE_B64" >nul && set "HASKEY=1"
if "!HASKEY!"=="1" (
  echo     klic uz je na GitHubu ulozeny
) else (
  if not exist keystore\alchymie-release.jks ( echo Chybi slozka keystore s klicem a na GitHubu klic neni. & exit /b 1 )
  for /f "tokens=1,* delims==" %%a in ('findstr /b "storePassword=" keystore\keystore.properties') do set "KPW=%%b"
  powershell -NoProfile -Command "[Convert]::ToBase64String([IO.File]::ReadAllBytes('keystore\alchymie-release.jks'))" | gh secret set ALCHYMIE_KEYSTORE_B64 -R "%GHU%/%REPO%"
  gh secret set ALCHYMIE_KEYSTORE_PASSWORD -R "%GHU%/%REPO%" --body "!KPW!"
  echo     klic nahran do GitHub Secrets
)

echo ==^> Nahravam do %GHU%/%REPO%
set "RB="
for /f "tokens=1" %%h in ('git ls-remote origin refs/heads/main 2^>nul') do set "RB=%%h"
if "!NEWGIT!"=="1" (
  git push -q -f -u origin HEAD:main
) else (
  git pull -q --rebase origin main
  if errorlevel 1 ( git rebase --abort & echo Lokalni a GitHub verze se rozchazeji, vyres rucne. & exit /b 1 )
  git push -q -u origin HEAD:main
)
if errorlevel 1 ( echo Nahrani selhalo & exit /b 1 )
for /f "delims=" %%h in ('git rev-parse HEAD') do if "%%h"=="!RB!" set "CHANGED=0"

echo ==^> Cekam na spusteni buildu
for /f "delims=" %%c in ('git rev-parse HEAD') do set "COMMIT=%%c"
set "OLD=,"
for /f "delims=" %%r in ('gh run list -R "%GHU%/%REPO%" --commit !COMMIT! --json databaseId -q ".[].databaseId" 2^>nul') do set "OLD=!OLD!%%r,"
if "!CHANGED!"=="0" gh workflow run build.yml -R "%GHU%/%REPO%" --ref main
set "RUN="
for /l %%i in (1,1,40) do (
  if not defined RUN (
    for /f "delims=" %%r in ('gh run list -R "%GHU%/%REPO%" --commit !COMMIT! --limit 5 --json databaseId -q ".[].databaseId" 2^>nul') do (
      if not defined RUN echo !OLD! | findstr /c:",%%r," >nul || set "RUN=%%r"
    )
    if not defined RUN timeout /t 3 /nobreak >nul
  )
)
if not defined RUN ( echo Build se nespustil, zkontroluj https://github.com/%GHU%/%REPO%/actions & exit /b 1 )

echo ==^> Build bezi (obvykle 3-5 minut)
gh run watch %RUN% -R "%GHU%/%REPO%" --exit-status
if errorlevel 1 (
  echo Build selhal. Vypis chyby:
  gh run view %RUN% -R "%GHU%/%REPO%" --log-failed
  exit /b 1
)

echo ==^> Stahuji APK
if exist dist rmdir /s /q dist
mkdir dist
gh run download %RUN% -R "%GHU%/%REPO%" -n Alchymie-apk -D dist
echo.
echo Hotovo: %CD%\dist\Alchymie.apk
for /f "delims=" %%t in ('gh release list -R "%GHU%/%REPO%" --limit 1 --json tagName -q ".[0].tagName" 2^>nul') do echo Release: https://github.com/%GHU%/%REPO%/releases/tag/%%t
echo Vzdy nejnovejsi APK: https://github.com/%GHU%/%REPO%/releases/latest/download/Alchymie.apk

if /i "%~1"=="install" (
  where adb >nul 2>&1 && adb install -r dist\Alchymie.apk || echo adb nenalezen, APK zkopiruj do telefonu rucne.
)
endlocal
