@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "MANIFEST=%~dp0mods.json"
set "STATE_FILE=%LOCALAPPDATA%\SPTModUpdater\installed_mods.json"

echo Syncing SPT mods from GitHub...
git fetch origin
git reset --hard origin/main
if errorlevel 1 (
    echo [ERROR] Git sync failed.
    goto :fail
)

if not exist "%MANIFEST%" (
    echo [ERROR] Manifest not found: %MANIFEST%
    goto :fail
)

REM Locate 7-Zip (bundled tools folder first, then PATH, then default install)
set "SEVENZIP="
if exist "%~dp0tools\7za.exe" set "SEVENZIP=%~dp0tools\7za.exe"
if not defined SEVENZIP (
    where 7z.exe >nul 2>&1 && set "SEVENZIP=7z.exe"
)
if not defined SEVENZIP (
    if exist "%ProgramFiles%\7-Zip\7z.exe" set "SEVENZIP=%ProgramFiles%\7-Zip\7z.exe"
)
if not defined SEVENZIP (
    echo [ERROR] 7-Zip was not found.
    echo Put 7za.exe in a "tools" folder next to this script, or install 7-Zip.
    goto :fail
)

REM Parse manifest into tab-separated rows: name<TAB>version<TAB>url<TAB>dest
set "ROWS=%TEMP%\spt_manifest_%RANDOM%.tsv"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$m = Get-Content -Raw -LiteralPath '%MANIFEST%' | ConvertFrom-Json;" ^
    "foreach ($item in $m.mods) {" ^
    "  $name = ($item.name -replace '[\r\n\t]', ' ');" ^
    "  $ver  = ([string]$item.version) -replace '[\r\n\t]', '';" ^
    "  $url  = [string]$item.url;" ^
    "  $dest = if ([string]::IsNullOrWhiteSpace($item.dest)) { '.' } else { [string]$item.dest };" ^
    "  [Console]::Out.WriteLine($name + \"`t\" + $ver + \"`t\" + $url + \"`t\" + $dest)" ^
    "}" > "%ROWS%"

if errorlevel 1 (
    echo [ERROR] Failed to read mods.json.
    goto :fail
)

for /f "usebackq tokens=1,2,3,4 delims=	" %%A in ("%ROWS%") do (
    call :install_archive "%%A" "%%B" "%%C" "%%D"
    if errorlevel 1 (
        del /q "%ROWS%" >nul 2>&1
        goto :fail
    )
)

del /q "%ROWS%" >nul 2>&1
echo.
echo Done! Mods are up to date.
pause
exit /b 0

:install_archive
set "NAME=%~1"
set "VER=%~2"
set "URL=%~3"
set "DEST=%~4"
set "SAFE_NAME=%NAME: =_%"
set "TMP_FILE=%TEMP%\spt_%SAFE_NAME%.archive"
set "TMP_DIR=%TEMP%\spt_%SAFE_NAME%_extract"

if "%URL%"=="" (
    echo Skipping %NAME% ^(no URL set^).
    exit /b 0
)

if not "%VER%"=="" (
    call :check_installed_version "%NAME%" "%VER%"
    if !errorlevel! EQU 0 (
        echo %NAME% is already at v%VER% - skipping download.
        exit /b 0
    )
)

echo.
echo Downloading %NAME% ^(v%VER%^)...
curl.exe -fSL --retry 3 --retry-delay 2 -o "%TMP_FILE%" "%URL%"
if errorlevel 1 (
    echo [ERROR] Failed to download %NAME%.
    exit /b 1
)

if exist "%TMP_DIR%" rmdir /s /q "%TMP_DIR%"
mkdir "%TMP_DIR%" >nul 2>&1

echo Extracting %NAME%...
"%SEVENZIP%" x "%TMP_FILE%" -o"%TMP_DIR%" -y >nul
if errorlevel 1 (
    echo [ERROR] Failed to extract %NAME%. Check that the URL is a direct archive link.
    exit /b 1
)

if not exist "%DEST%" mkdir "%DEST%" >nul 2>&1
robocopy "%TMP_DIR%" "%DEST%" /E /NFL /NDL /NJH /NJS /NC /NS
if %errorlevel% GEQ 8 (
    echo [ERROR] Failed to copy %NAME% files to %DEST%.
    exit /b 1
)

del /q "%TMP_FILE%" >nul 2>&1
rmdir /s /q "%TMP_DIR%" >nul 2>&1

if not "%VER%"=="" (
    call :save_installed_version "%NAME%" "%VER%"
    if errorlevel 1 exit /b 1
)

echo %NAME% updated to v%VER%.
exit /b 0

:check_installed_version
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$p = '%STATE_FILE%';" ^
    "if (-not (Test-Path -LiteralPath $p)) { exit 1 };" ^
    "$s = Get-Content -Raw -LiteralPath $p | ConvertFrom-Json;" ^
    "$cur = $s.'%~1';" ^
    "if ($cur -eq '%~2') { exit 0 } else { exit 1 }"
exit /b %errorlevel%

:save_installed_version
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$p = '%STATE_FILE%';" ^
    "$dir = Split-Path -Parent $p;" ^
    "if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null };" ^
    "$s = @{};" ^
    "if (Test-Path -LiteralPath $p) {" ^
    "  $existing = Get-Content -Raw -LiteralPath $p | ConvertFrom-Json;" ^
    "  foreach ($prop in $existing.PSObject.Properties) { $s[$prop.Name] = [string]$prop.Value }" ^
    "};" ^
    "$s['%~1'] = '%~2';" ^
    "$s | ConvertTo-Json | Set-Content -LiteralPath $p -Encoding UTF8"
exit /b %errorlevel%

:fail
echo.
echo Update finished with errors.
pause
exit /b 1
