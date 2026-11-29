#!/bin/bash
# Publishes the website (GitHub Pages, branch gh-pages): site/ + manifest.json and the port's files from
# make_switch_pck.py --manifest + the release NRO (no game art: the page puts the player's own game icon on it).
# Run it for every release, after building the NRO, so the site always hands out the newest one. The branch is
# replaced each time (one commit), so old NROs do not pile up in the repository.
# usage: tools/publish_site.sh <buckshot_roulette.nro> <version>        publish
#        tools/publish_site.sh <buckshot_roulette.nro> <version> --local <dir>   only assemble it (to test locally)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NRO="${1:?path to the release buckshot_roulette.nro}"
VERSION="${2:?port version, e.g. 1.0.0}"
[ -f "$NRO" ] || { echo "no NRO at $NRO"; exit 1; }
if [ "${3:-}" = "--local" ]; then
	W="${4:?folder}"
	rm -rf "$W"; mkdir -p "$W"
else
	W="$(mktemp -d)"
	trap 'rm -rf "$W"' EXIT
fi
cp "$ROOT"/site/* "$W/"
python3 "$ROOT/tools/make_switch_pck.py" --manifest "$W" "$VERSION"
cp "$NRO" "$W/files/buckshot_roulette.nro"
touch "$W/.nojekyll"
if [ "${3:-}" = "--local" ]; then
	echo "assembled in $W (test: cd \"$W\" && python3 -m http.server)"
	exit 0
fi
REMOTE="$(git -C "$ROOT" remote get-url origin)"
git -C "$W" init -q -b gh-pages
git -C "$W" add -A
git -C "$W" -c user.name="$(git -C "$ROOT" config user.name)" -c user.email="$(git -C "$ROOT" config user.email)" \
	commit -q -m "Website for $VERSION ($(git -C "$ROOT" describe --always))"
git -C "$W" push -q -f "$REMOTE" gh-pages
echo "published to gh-pages (turn Pages on for that branch once, in the repo settings)"
