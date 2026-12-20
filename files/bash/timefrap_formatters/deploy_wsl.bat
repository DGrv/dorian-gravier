@echo off
rem Copy Timetrap formatters (sum_*.rb and oneline.rb) from this folder to WSL.
set "DEST=\\wsl$\Ubuntu\home\dori\.timetrap\formatters"

if not exist "%DEST%\" (
    echo Destination not found: %DEST%
    echo Is WSL Ubuntu running?
    exit /b 1
)

copy /Y "%~dp0sum_*.rb" "%DEST%\"
copy /Y "%~dp0oneline.rb" "%DEST%\"
