@echo off
rem Removes the Buckshot Roulette NX crossplay mod from the Steam version of the game.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0mod\install-windows.ps1" -Uninstall %*
pause
