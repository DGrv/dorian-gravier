@echo off
title Cleanup - Temp and Scoop

echo ============================================================
echo   CLEANUP: Temp folder + Scoop
echo ============================================================
echo.

:: ------------------------------------------------------------
:: 1. Temp folder
:: %LOCALAPPDATA%\Temp (C:\Users\<YourName>\AppData\Local\Temp) is your
:: user's temporary files folder. Installers, updates and apps leave files
:: there and often never delete them, so it grows to several GB.
:: It's safe to empty. Files still in use are skipped.
:: ------------------------------------------------------------
echo [1/3] Emptying the Temp folder: %TEMP%
echo       Files still in use will be skipped.
powershell -NoProfile -Command "Remove-Item -Path '%TEMP%\*' -Recurse -Force -ErrorAction SilentlyContinue"
echo       Done.
echo.

:: ------------------------------------------------------------
:: 2. Scoop: remove old versions of installed apps
:: "call" is needed, otherwise the batch file stops after the scoop command.
:: ------------------------------------------------------------
echo [2/3] Removing old versions of Scoop apps...
call scoop cleanup --all
echo.

:: ------------------------------------------------------------
:: 3. Scoop: delete downloaded installers (cache)
:: ------------------------------------------------------------
echo [3/3] Clearing the Scoop download cache...
call scoop cache rm *
echo.

echo ============================================================
echo   Cleanup finished.
echo ============================================================
pause