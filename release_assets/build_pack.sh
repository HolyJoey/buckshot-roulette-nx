#!/bin/sh
# Builds the Switch game pack from YOUR OWN Steam copy of Buckshot Roulette (Linux / macOS / Steam Deck).
# Works with the Windows or the Linux Steam build (same game data).
# Usage: sh build_pack.sh                         (looks in the usual Steam folders)
#        sh build_pack.sh "/path/to/Buckshot Roulette.exe"   (or "Buckshot Roulette.x86_64")
# Resolve a relative game path before changing into this folder.
case "$1" in
  "") EXE="" ;;
  /*) EXE="$1" ;;
  *) EXE="$PWD/$1" ;;
esac
cd "$(dirname "$0")" || exit 1

GAME="steamapps/common/Buckshot Roulette"
if [ -z "$EXE" ]; then
  for base in "$HOME/.steam/steam" "$HOME/.steam/debian-installation" "$HOME/.local/share/Steam" \
              "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam" "$HOME/Library/Application Support/Steam"; do
    for bin in "Buckshot Roulette_windows/Buckshot Roulette.exe" "Buckshot Roulette_linux/Buckshot Roulette.x86_64"; do
      if [ -f "$base/$GAME/$bin" ]; then EXE="$base/$GAME/$bin"; break 2; fi
    done
  done
fi
if [ -z "$EXE" ] || [ ! -f "$EXE" ]; then
  echo "Could not find the game. Pass its path: sh build_pack.sh \"/path/to/Buckshot Roulette.exe\""
  exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
  echo "Python 3 is needed (python3 not found)."
  exit 1
fi

python3 pc/make_switch_pck.py "$EXE" switch/buckshot_roulette/buckshot_roulette.pck --icon-nro switch/buckshot_roulette/buckshot_roulette.nro || { echo "Building the pack failed."; exit 1; }
echo
echo "Done. Copy the \"switch\" folder to the root of your SD card."
