#!/bin/bash
# Builds the Switch engine (buckshot_roulette.nro) on Linux, inside the nxvk toolchain container (devkitPro + Python).
# No devkitPro install on the host is needed; podman (or docker: CONTAINER=docker) is.
#
# Needs:
#   godot/                  Godot 4.1.1-stable with engine/godot-4.1.1-switch.patch applied
#   $NXVK_GL_PKG            nxvk GL package with lib/libnvk_gl_hooked.a (see nxvk/build_gl.sh); default ../nxvk-pkg-gl
#   $SCONS_DIR              a directory containing the SCons package (e.g. the unpacked SCons wheel), if the image has no scons
#   image "nxvk"            built by nxvk's `make image` (FROM devkitpro/devkita64)
#
#   $ICON                   optional 256x256 JPEG for the homebrew menu (default: devkitPro's standard icon). For a
#                           personal build, the game's own icon can be used: it is game art, so it is never committed.
#
# usage: tools/build_switch.sh [version]       -> out/buckshot_roulette.nro
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
CONTAINER="${CONTAINER:-podman}"
IMAGE="${IMAGE:-nxvk}"
NXVK_GL_PKG="$(cd "${NXVK_GL_PKG:-$ROOT/../nxvk-pkg-gl}" && pwd)"
JOBS="${JOBS:-$(nproc)}"
MOUNTS=(-v "$ROOT:/src:z" -v "$NXVK_GL_PKG:/nxvk-pkg-gl:ro,z")
ICON_ARG=""
if [ -n "${ICON:-}" ]; then
  [ -f "$ICON" ] || { echo "icon not found: $ICON"; exit 1; }
  MOUNTS+=(-v "$(cd "$(dirname "$ICON")" && pwd)/$(basename "$ICON"):/icon.jpg:ro,z")
  ICON_ARG="--icon=/icon.jpg"
fi
PYPATH=""
if [ -n "${SCONS_DIR:-}" ]; then
  MOUNTS+=(-v "$(cd "$SCONS_DIR" && pwd):/scons:ro,z")
  PYPATH=/scons
fi
[ -f "$NXVK_GL_PKG/lib/libnvk_gl_hooked.a" ] || { echo "no libnvk_gl_hooked.a in $NXVK_GL_PKG"; exit 1; }
mkdir -p "$ROOT/out"

"$CONTAINER" run --rm "${MOUNTS[@]}" -w /src/godot -e NXVK_GL_PKG=/nxvk-pkg-gl -e DEVKITPRO=/opt/devkitpro \
  -e PYTHONPATH="$PYPATH" "$IMAGE" bash -c "
    set -e
    python3 -c 'import sys; from SCons.Script.Main import main; sys.argv = [\"scons\"] + sys.argv[1:]; main()' \
      platform=switch target=template_release -j$JOBS
    T=/opt/devkitpro/tools/bin
    \$T/nacptool --create 'Buckshot Roulette' 'Mike Klubnika - port by HolyJoey' '$VERSION' /src/out/br.nacp
    \$T/elf2nro bin/godot.switch.template_release.arm64.elf /src/out/buckshot_roulette.nro \
      --nacp=/src/out/br.nacp $ICON_ARG
    ls -la /src/out/buckshot_roulette.nro"
