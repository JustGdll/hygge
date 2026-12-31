@echo off
cd /d "%~dp0"
echo Checking for mod changes...
git status -s
echo.

git add -A
set /p msg="Enter update note (or press Enter for 'Updated mods'): "
if "%msg%"=="" set msg=Updated mods

git commit -m "%msg%"
if errorlevel 1 (
    echo.
    echo No changes to push.
    pause
    exit /b
)

echo.
echo Pushing to GitHub...
git push
echo.
echo Done! Your friends can update mods now.
pause
