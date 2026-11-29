@echo off
rem Installs the Buckshot Roulette NX crossplay mod into the Steam version of the game.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0mod\install-windows.ps1" %*
pause
