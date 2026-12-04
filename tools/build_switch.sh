#!/bin/bash
# Builds the Switch engine (out/buckshot_roulette.nro) on Linux, inside devkitPro's devkitA64 container image.
# No devkitPro install on the host is needed; podman (or docker: CONTAINER=docker) is.
#
# Needs:
#   $GODOT_DIR              Godot 4.1.1-stable with engine/godot-4.1.1-switch.patch applied; default godot/
#   $DKGL_PKG               uam built as a library (engine/README.md): lib/libuam.a + include/uam_lib.h; default ../deko-pkg
#   $SCONS_DIR              a directory containing the SCons package (e.g. the unpacked SCons wheel); the image has none
#   image                   default docker.io/devkitpro/devkita64 (has deko3d); IMAGE=... for another one
#
#   $ICON                   optional 256x256 JPEG for the homebrew menu (default: devkitPro's standard icon). For a
#                           personal build, the game's own icon can be used: it is game art, so it is never committed.
#
# usage: tools/build_switch.sh [version]       -> out/buckshot_roulette.nro
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
CONTAINER="${CONTAINER:-podman}"
IMAGE="${IMAGE:-docker.io/devkitpro/devkita64}"
DKGL_PKG="$(cd "${DKGL_PKG:-$ROOT/../deko-pkg}" && pwd)"
JOBS="${JOBS:-$(nproc)}"
[ -f "$DKGL_PKG/lib/libuam.a" ] || { echo "no lib/libuam.a in $DKGL_PKG (see engine/README.md)"; exit 1; }
[ -n "${SCONS_DIR:-}" ] || { echo "set SCONS_DIR to a folder containing the SCons package"; exit 1; }
GODOT_DIR="$(cd "${GODOT_DIR:-$ROOT/godot}" && pwd)"
[ -f "$GODOT_DIR/platform/switch/dkgl/dkgl_core.cpp" ] || { echo "$GODOT_DIR is not a patched Godot 4.1.1 (see engine/README.md)"; exit 1; }
MOUNTS=(-v "$GODOT_DIR:/src/godot:z" -v "$ROOT/out:/src/out:z" -v "$DKGL_PKG:/deko-pkg:ro,z" -v "$(cd "$SCONS_DIR" && pwd):/scons:ro,z")
mkdir -p "$ROOT/out"
ICON_ARG=""
if [ -n "${ICON:-}" ]; then
  [ -f "$ICON" ] || { echo "icon not found: $ICON"; exit 1; }
  MOUNTS+=(-v "$(cd "$(dirname "$ICON")" && pwd)/$(basename "$ICON"):/icon.jpg:ro,z")
  ICON_ARG="--icon=/icon.jpg"
fi
"$CONTAINER" run --rm "${MOUNTS[@]}" -w /src/godot -e DKGL_PKG=/deko-pkg -e DEVKITPRO=/opt/devkitpro \
  -e PYTHONPATH=/scons "$IMAGE" bash -c "
    set -e
    python3 -c 'import sys; from SCons.Script.Main import main; sys.argv = [\"scons\"] + sys.argv[1:]; main()' \
      platform=switch target=template_release -j$JOBS
    T=/opt/devkitpro/tools/bin
    \$T/nacptool --create 'Buckshot Roulette' 'Mike Klubnika - port by HolyJoey' '$VERSION' /src/out/br.nacp
    \$T/elf2nro bin/godot.switch.template_release.arm64.elf /src/out/buckshot_roulette.nro \
      --nacp=/src/out/br.nacp $ICON_ARG
    ls -la /src/out/buckshot_roulette.nro"
