#!/bin/bash
# Builds dist/BuckshotRouletteNX-<version>.zip (no game files): the Linux counterpart of package_release.ps1.
# Needs out/buckshot_roulette.nro from tools/build_switch.sh, and zip.
# usage: tools/package_release.sh [version]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
NAME="BuckshotRouletteNX-$VERSION"
STAGE="$ROOT/dist/$NAME"
NRO="$ROOT/out/buckshot_roulette.nro"
[ -f "$NRO" ] || { echo "missing $NRO: run tools/build_switch.sh first"; exit 1; }
command -v zip >/dev/null || { echo "zip is needed"; exit 1; }

rm -rf "$STAGE" "$ROOT/dist/$NAME.zip"
mkdir -p "$STAGE/switch/buckshot_roulette" "$STAGE/pc/patch/nx" "$STAGE/pc/patch/steam_stub" "$STAGE/docs"
cp "$NRO" "$STAGE/switch/buckshot_roulette/"
cp "$ROOT/release_assets/build_pack.bat" "$ROOT/release_assets/build_pack.sh" "$STAGE/"
chmod +x "$STAGE/build_pack.sh"
cp "$ROOT/tools/make_switch_pck.py" "$ROOT/tools/pcklib.py" "$STAGE/pc/"
cp "$ROOT"/patch/nx/*.gd "$STAGE/pc/patch/nx/"
cp "$ROOT"/patch/steam_stub/*.gd "$STAGE/pc/patch/steam_stub/"
cp "$ROOT/README.md" "$STAGE/"
cp "$ROOT/docs/ADVANCED.md" "$STAGE/docs/"
cp -r "$ROOT/LICENSES" "$STAGE/"

(cd "$STAGE" && zip -qr "../$NAME.zip" .)

# The PC crossplay mod: override.cfg + nx_crossplay/ (its patcher and the same multiplayer scripts as the Switch).
MOD="$ROOT/dist/BuckshotRouletteNX-crossplay-mod-$VERSION"
rm -rf "$MOD" "$MOD.zip"
mkdir -p "$MOD/nx_crossplay"
cp "$ROOT/mods/pc_crossplay/override.cfg" "$ROOT/mods/pc_crossplay/README.txt" "$MOD/"
cp "$ROOT/mods/pc_crossplay/nx_crossplay/NxCrossplay.gd" "$ROOT"/patch/steam_stub/SteamStub.gd "$ROOT"/patch/steam_stub/SteamNet.gd "$MOD/nx_crossplay/"
(cd "$MOD" && zip -qr "../$(basename "$MOD").zip" .)
ls -la "$MOD.zip"
ls -la "$ROOT/dist/$NAME.zip"
