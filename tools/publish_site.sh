#!/bin/bash
# Publishes the website (GitHub Pages, branch gh-pages): site/ + manifest.json and the port's files from
# make_switch_pck.py --manifest + the Switch program. Run it for every release, after building the NRO, so the site
# always hands out the newest one. The branch is replaced each time (one commit), so old NROs do not pile up.
# usage: tools/publish_site.sh out/buckshot_roulette.nro
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NRO="${1:?path to buckshot_roulette.nro}"
[ -f "$NRO" ] || { echo "no NRO at $NRO"; exit 1; }
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
cp "$ROOT"/site/* "$W/"
python3 "$ROOT/tools/make_switch_pck.py" --manifest "$W"
cp "$NRO" "$W/files/buckshot_roulette.nro"
touch "$W/.nojekyll"
REMOTE="$(git -C "$ROOT" remote get-url origin)"
git -C "$W" init -q -b gh-pages
git -C "$W" add -A
git -C "$W" -c user.name="$(git -C "$ROOT" config user.name)" -c user.email="$(git -C "$ROOT" config user.email)" \
  commit -q -m "Website for $(git -C "$ROOT" describe --always)"
git -C "$W" push -q -f "$REMOTE" gh-pages
echo "published to gh-pages (enable Pages on that branch once in the repo settings)"
