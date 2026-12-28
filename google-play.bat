@echo off
chcp 65001 >nul
rem Potreba: Git a GitHub CLI (winget install Git.Git GitHub.cli)
cd /d "%~dp0"
if exist "%ProgramFiles%\Git\bin\bash.exe" ( "%ProgramFiles%\Git\bin\bash.exe" google-play.sh %* ) else ( echo Chybi Git: winget install Git.Git )
pause
