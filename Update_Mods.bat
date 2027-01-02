@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "MANIFEST=%~dp0mods.json"
set "STATE_FILE=%LOCALAPPDATA%\SPTModUpdater\installed_mods.json"

if not exist "%MANIFEST%" (
    echo [ERROR] Manifest not found: %MANIFEST%
    goto :fail
)

if "%SKIP_GIT_RESET%"=="1" (
    echo Skipping git reset because SKIP_GIT_RESET=1.
) else (
    echo Syncing SPT mods from GitHub...
    copy /y "%MANIFEST%" "%TEMP%\spt_mods_local.json" >nul 2>&1
    git fetch origin
    git reset --hard origin/main
    if errorlevel 1 (
        echo [ERROR] Git sync failed.
        goto :fail
    )
    REM If you want local mods.json edits to win over GitHub temporarily, uncomment the next line:
    REM copy /y "%TEMP%\spt_mods_local.json" "%MANIFEST%" >nul 2>&1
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
set "SPT_MANIFEST=%MANIFEST%"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$m = Get-Content -Raw -LiteralPath $env:SPT_MANIFEST | ConvertFrom-Json;" ^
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

if not "%FORCE_REINSTALL%"=="1" (
    if not "%VER%"=="" (
        call :check_installed_version "%NAME%" "%VER%"
        if !errorlevel! EQU 0 (
            echo %NAME% is already at v%VER% - skipping download.
            exit /b 0
        )
    )
)

echo.
echo Downloading %NAME% ^(v%VER%^)...
echo URL: %URL%
curl.exe -fSL -C - --retry 5 --retry-delay 3 --retry-all-errors -o "%TMP_FILE%" "%URL%"
if errorlevel 1 (
    echo [WARN] Standard download failed for %NAME%. Retrying with TLS 1.2...
    curl.exe -fSL -C - --tls-max 1.2 --retry 5 --retry-delay 3 --retry-all-errors -o "%TMP_FILE%" "%URL%"
    if errorlevel 1 (
        echo [ERROR] Failed to download %NAME%.
        exit /b 1
    )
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
set "SPT_STATE_FILE=%STATE_FILE%"
set "SPT_MOD_NAME=%~1"
set "SPT_MOD_VER=%~2"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$p = $env:SPT_STATE_FILE;" ^
    "if (-not (Test-Path -LiteralPath $p)) { exit 1 };" ^
    "try { $d = Get-Content -Raw -LiteralPath $p | ConvertFrom-Json } catch { exit 1 };" ^
    "if ($null -eq $d -or $null -eq $d.PSObject.Properties[$env:SPT_MOD_NAME]) { exit 1 };" ^
    "if ([string]$d.($env:SPT_MOD_NAME) -eq $env:SPT_MOD_VER) { exit 0 } else { exit 1 }"
exit /b %errorlevel%

:save_installed_version
set "SPT_STATE_FILE=%STATE_FILE%"
set "SPT_MOD_NAME=%~1"
set "SPT_MOD_VER=%~2"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$p = $env:SPT_STATE_FILE;" ^
    "$dir = Split-Path -Parent $p;" ^
    "if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null };" ^
    "$d = @{};" ^
    "if (Test-Path -LiteralPath $p) { try { $raw = Get-Content -Raw -LiteralPath $p | ConvertFrom-Json; if ($raw) { $raw.PSObject.Properties | ForEach-Object { $d[$_.Name] = $_.Value } } } catch {} };" ^
    "$d[$env:SPT_MOD_NAME] = $env:SPT_MOD_VER;" ^
    "$d | ConvertTo-Json | Set-Content -LiteralPath $p -Encoding UTF8"
exit /b %errorlevel%

:fail
echo.
echo Update failed.
pause
exit /b 1
