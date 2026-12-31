@echo off
cd /d "%~dp0"
echo Setting up SPT mod sync from GitHub...
echo.

git init
git remote add origin https://github.com/JustGdll/hygge.git 2>nul
if errorlevel 1 (
    git remote set-url origin https://github.com/JustGdll/hygge.git
)

git fetch origin
git checkout -B main origin/main
git reset --hard origin/main

echo.
echo Setup complete! Your mods are synced.
echo In the future, just run Update_Mods.bat to get new updates.
pause
