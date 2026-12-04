@echo off
rem Alchymie - sestaveni APK na Windows
rem   build.bat            sestavi dist\Alchymie.apk
rem   build.bat install    sestavi a nainstaluje do telefonu pres adb (USB ladeni)
setlocal EnableDelayedExpansion
cd /d "%~dp0"
echo Alchymie - lokalni build v4

if defined ANDROID_HOME (set "SDK=%ANDROID_HOME%") else if defined ANDROID_SDK_ROOT (set "SDK=%ANDROID_SDK_ROOT%") else (set "SDK=%LOCALAPPDATA%\Android\Sdk")
set "CMDLINE_ZIP=commandlinetools-win-11076708_latest.zip"

echo ==^> Hledam JDK 17-24 (Gradle 8 neumi bezet na Jave 25+)
set "JH="
if defined JAVA_HOME call :chk "%JAVA_HOME%"
if not defined JH for /d %%d in ("%ProgramFiles%\Eclipse Adoptium\jdk-21*" "%ProgramFiles%\Microsoft\jdk-21*" "%ProgramFiles%\Java\jdk-21*" "%ProgramFiles%\Eclipse Adoptium\jdk-17*" "%ProgramFiles%\Microsoft\jdk-17*" "%ProgramFiles%\Java\jdk-17*") do if not defined JH call :chk "%%~d"
if not defined JH for /f "delims=" %%j in ('where java 2^>nul') do if not defined JH call :chk "%%~dpj.."
if not defined JH (
  set "JDIR=%LOCALAPPDATA%\alchymie\jdk-21"
  call :chk "!JDIR!"
)
if not defined JH (
  echo Nenasel jsem JDK 17-24, stahuji prenosne JDK 21 ^(Temurin^) do !JDIR!
  set "TMPJ=%TEMP%\alchymie_jdk"
  if exist "!TMPJ!" rmdir /s /q "!TMPJ!"
  mkdir "!TMPJ!"
  powershell -NoProfile -Command "Invoke-WebRequest -Uri 'https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jdk/hotspot/normal/eclipse' -OutFile '!TMPJ!\jdk.zip'; Expand-Archive -Path '!TMPJ!\jdk.zip' -DestinationPath '!TMPJ!\x' -Force"
  if errorlevel 1 ( echo Stazeni JDK selhalo & exit /b 1 )
  if exist "!JDIR!" rmdir /s /q "!JDIR!"
  for /d %%d in ("!TMPJ!\x\*") do move "%%~d" "!JDIR!" >nul
  rmdir /s /q "!TMPJ!"
  call :chk "!JDIR!"
)
if not defined JH ( echo Nepodarilo se pripravit JDK 21 & exit /b 1 )
set "JAVA_HOME=%JH%"
set "PATH=%JH%\bin;%PATH%"
echo     pouzivam %JH%

set "SDKM=%SDK%\cmdline-tools\latest\bin\sdkmanager.bat"
if not exist "%SDKM%" (
  echo ==^> Android SDK nenalezeno, stahuji command-line tools do %SDK%
  if not exist "%SDK%\cmdline-tools" mkdir "%SDK%\cmdline-tools"
  set "TMPD=%TEMP%\alchymie_sdk"
  if exist "!TMPD!" rmdir /s /q "!TMPD!"
  mkdir "!TMPD!"
  powershell -NoProfile -Command "Invoke-WebRequest -Uri 'https://dl.google.com/android/repository/%CMDLINE_ZIP%' -OutFile '!TMPD!\%CMDLINE_ZIP%'; Expand-Archive -Path '!TMPD!\%CMDLINE_ZIP%' -DestinationPath '!TMPD!' -Force"
  if errorlevel 1 ( echo Stazeni selhalo & exit /b 1 )
  if exist "%SDK%\cmdline-tools\latest" rmdir /s /q "%SDK%\cmdline-tools\latest"
  move "!TMPD!\cmdline-tools" "%SDK%\cmdline-tools\latest" >nul
  rmdir /s /q "!TMPD!"
)

echo ==^> Instaluji SDK platformu 34 a build-tools (jen poprve)
(for /l %%i in (1,1,20) do @echo y) | call "%SDKM%" --sdk_root="%SDK%" --licenses >nul
call "%SDKM%" --sdk_root="%SDK%" "platforms;android-34" "build-tools;34.0.0" "platform-tools" >nul
if errorlevel 1 ( echo Instalace SDK selhala & exit /b 1 )

set "SDKF=%SDK:\=/%"
> local.properties echo sdk.dir=%SDKF%

echo ==^> Sestavuji APK
call gradlew.bat --no-daemon assembleRelease
if errorlevel 1 ( echo Sestaveni selhalo & exit /b 1 )

if not exist dist mkdir dist
copy /y app\build\outputs\apk\release\app-release.apk dist\Alchymie.apk >nul
echo.
echo Hotovo: %CD%\dist\Alchymie.apk

if /i "%~1"=="install" (
  echo ==^> Instaluji do telefonu
  "%SDK%\platform-tools\adb.exe" install -r dist\Alchymie.apk
)
endlocal
exit /b 0

:chk
if not exist "%~1\bin\javac.exe" exit /b 0
for /f "tokens=3" %%v in ('"%~1\bin\java.exe" -version 2^>^&1 ^| findstr /i "version"') do set "JV=%%~v"
for /f "delims=." %%m in ("%JV%") do set "JM=%%m"
if %JM% GEQ 17 if %JM% LEQ 24 set "JH=%~f1"
exit /b 0
