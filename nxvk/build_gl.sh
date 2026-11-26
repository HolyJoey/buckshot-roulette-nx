#!/bin/bash
# Builds nxvk's GL (Zink) package for Buckshot Roulette NX. Stock nxvk: no source changes are needed.
#
# Run inside the nxvk build container with the nxvk tree at /work and an output folder at /out, e.g.
#   docker run --rm -v nxvk-work:/work -v "<pkg dir>:/out" nxvk:latest bash /out/build_gl.sh
# Afterwards make the hooked archive the Godot build links (see godot/platform/switch/detect.py):
#   aarch64-none-elf-objcopy --redefine-sym vk_icdGetInstanceProcAddr=nx_hook_GetInstanceProcAddr \
#       --redefine-sym vk_common_GetDeviceProcAddr=nx_hook_GetDeviceProcAddr lib/libnvk_gl.a lib/libnvk_gl_hooked.a
set -e
cd /work
CONTAINER= make gl 2>&1 | tail -3
mkdir -p /out/lib
cp -r switch/build/pkg/lib/. /out/lib/
ls -la /out/lib
