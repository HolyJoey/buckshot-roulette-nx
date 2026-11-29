#!/bin/bash
# Buckshot Roulette NX crossplay mod: installer for the Steam version on Linux and Steam Deck.
# Finds the game in your Steam libraries and puts both parts in place:
#   override.cfg  -> the game folder (next to the game's program)
#   nx_crossplay  -> the game's user folder (the game only loads extra scripts from there)
# usage: ./install-linux.sh [--uninstall] [game folder]
#   The game folder is only needed when the game is not found by itself
#   (Steam: right-click Buckshot Roulette > Manage > Browse local files).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILES="$HERE/mod"
APPID=2835570
UNINSTALL=0
GIVEN=""
for a in "$@"; do
	case "$a" in
		--uninstall|-u) UNINSTALL=1 ;;
		*) GIVEN="$a" ;;
	esac
done

finish() {
	echo
	if [ -t 0 ]; then read -rp "Press Enter to close. " _; fi
	exit "$1"
}

# --- find the game ---------------------------------------------------------------------------------------------
steam_roots() {
	for r in "$HOME/.steam/steam" "$HOME/.steam/root" "$HOME/.local/share/Steam" "$HOME/.steam/debian-installation" \
		"$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam" "$HOME/.var/app/com.valvesoftware.Steam/.steam/steam" \
		"$HOME/snap/steam/common/.local/share/Steam"; do
		[ -d "$r/steamapps" ] && echo "$r"
	done
}
libraries() {
	steam_roots | while IFS= read -r r; do
		echo "$r"
		[ -f "$r/steamapps/libraryfolders.vdf" ] && sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$r/steamapps/libraryfolders.vdf"
	done
}

# prints one "library<TAB>build folder" line per installed build (_linux and/or _windows), without duplicates
find_builds() {
	local seen="" lib real game b
	if [ -n "$GIVEN" ]; then
		game="${GIVEN%/}"
		# accept the build folder itself or the "Buckshot Roulette" folder above it
		case "$(basename "$game")" in "Buckshot Roulette_"*) game="$(dirname "$game")" ;; esac
		lib="$(cd "$game/../../.." 2>/dev/null && pwd)"
		for b in "$game/Buckshot Roulette_linux" "$game/Buckshot Roulette_windows"; do
			[ -d "$b" ] && printf '%s\t%s\n' "$lib" "$b"
		done
		return
	fi
	while IFS= read -r lib; do
		[ -d "$lib/steamapps/common/Buckshot Roulette" ] || continue
		real="$(cd "$lib/steamapps/common/Buckshot Roulette" && pwd -P)"
		case "$seen" in *"|$real|"*) continue ;; esac
		seen="$seen|$real|"
		for b in "$lib/steamapps/common/Buckshot Roulette/Buckshot Roulette_linux" "$lib/steamapps/common/Buckshot Roulette/Buckshot Roulette_windows"; do
			[ -d "$b" ] && printf '%s\t%s\n' "$lib" "$b"
		done
	done < <(libraries)
}

# the game's user folder for a build: the Linux build uses ~/.local/share, the Windows build (Proton) its own prefix
user_dirs() {
	local lib="$1" build="$2" d found=0
	if [[ "$build" == *_windows ]]; then
		echo "$lib/steamapps/compatdata/$APPID/pfx/drive_c/users/steamuser/AppData/Roaming/Godot/app_userdata/Buckshot Roulette"
		return
	fi
	for d in "${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Buckshot Roulette" \
		"$HOME/.var/app/com.valvesoftware.Steam/.local/share/godot/app_userdata/Buckshot Roulette" \
		"$HOME/.var/app/com.valvesoftware.Steam/data/godot/app_userdata/Buckshot Roulette"; do
		if [ -d "$d" ]; then echo "$d"; found=1; fi
	done
	[ $found = 1 ] || echo "${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Buckshot Roulette"
}

ours() { [ -f "$1" ] && grep -q "nx_crossplay" "$1"; }

BUILDS="$(find_builds)"
if [ -z "$BUILDS" ]; then
	echo "Buckshot Roulette was not found in your Steam libraries."
	echo "Run this again with the game folder (Steam: right-click Buckshot Roulette > Manage > Browse local files):"
	echo "  ./install-linux.sh \"/path/to/steamapps/common/Buckshot Roulette\""
	finish 1
fi

STATUS=0
while IFS=$'\t' read -r LIB BUILD; do
	echo "Game: $BUILD"
	CFG="$BUILD/override.cfg"
	BACKUP="$BUILD/override.cfg.before-nx-crossplay"
	if [ $UNINSTALL = 1 ]; then
		if ours "$CFG"; then
			rm -f "$CFG" && echo "  removed override.cfg"
			if [ -f "$BACKUP" ]; then mv "$BACKUP" "$CFG" && echo "  put back your earlier override.cfg"; fi
		fi
		while IFS= read -r U; do
			if [ -d "$U/nx_crossplay" ]; then rm -rf "$U/nx_crossplay" && echo "  removed $U/nx_crossplay"; fi
		done < <(user_dirs "$LIB" "$BUILD")
		continue
	fi
	if [ -f "$CFG" ] && ! ours "$CFG"; then
		mv "$CFG" "$BACKUP" && echo "  kept your own override.cfg as override.cfg.before-nx-crossplay"
	fi
	if ! cp "$FILES/override.cfg" "$CFG"; then
		echo "  could not write $CFG"; STATUS=1; continue
	fi
	echo "  override.cfg -> game folder"
	while IFS= read -r U; do
		if mkdir -p "$U/nx_crossplay" && cp "$FILES"/nx_crossplay/*.gd "$U/nx_crossplay/"; then
			echo "  nx_crossplay -> $U"
		else
			echo "  could not write $U/nx_crossplay"; STATUS=1
		fi
	done < <(user_dirs "$LIB" "$BUILD")
done <<< "$BUILDS"

echo
if [ $UNINSTALL = 1 ]; then
	echo "Done: the crossplay mod is removed."
elif [ $STATUS = 0 ]; then
	echo "Done. Start Buckshot Roulette from Steam: the main menu now has MULTIPLAYER: CROSSPLAY."
	echo "Select it to switch between crossplay (Switch + modded PCs) and normal Steam lobbies (applies at the next start)."
else
	echo "Something could not be installed (see above)."
fi
finish $STATUS
