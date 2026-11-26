# buckshot_roulette-nx: advanced notes

## How it works

The game is a Godot 4.1.1 project with plain-text GDScript and no native plugins except GodotSteam. So the port is a
Switch build of Godot 4.1.1 that runs the game's own pack:

- `engine/godot-4.1.1-switch.patch` adds `platform/switch` to Godot 4.1.1-stable (libnx OS layer, display server with
  EGL, Joy-Con/touch input and a virtual mouse, audout audio) plus a few renderer changes.
- The game has its own controller mode (D-pad / A / B / X) and mouse mode; the engine adds a virtual mouse (right stick,
  ZR, touch) and swaps + and - so + opens the port menu.
- Rendering uses Godot's **Compatibility (OpenGL)** renderer on **Zink** from [nxvk](https://github.com/PalindromicBreadLoaf/nxvk)
  (OpenGL ES 3.2 over Mesa's NVK Vulkan driver), linked statically.
- `platform/switch/nx_zink_hook.cpp` sits between Zink and NVK: it forces vsync and paces presents for the 30 fps lock.
- The 3D scene renders at a lower scale (default 0.7) and is upscaled with a CAS sharpening pass; the UI stays sharp.
- `tools/make_switch_pck.py` (run by `build_pack.bat` / `build_pack.sh`) copies the game pack out of the Windows or
  Linux Steam build and adds:
  - `nx/SteamStub.gd`: an offline stand-in for the `Steam` singleton;
  - `nx/NxMenu.gd`: the port menu (+); it loads the scripts below;
  - `nx/NxCursor.gd`: draws the game's cursor;
  - `nx/NxCompat.gd`: renderer workarounds (per-object fade, dark lights, merged screen filters, hidden multiplayer);
  - `nx/NxControls.gd`: the left stick works like the D-pad in the game's controller mode;
  - `nx/NxWarmup.gd`: the first-start shader warm-up;
  - `nx/NxPreload.gd`: background scene loading and the "Loading..." text;
  - `nx/NxBench.gd`: the DEV performance test;
  - `nx/NxCheats.gd`: the CHEATS tab's actions;
  - an `override.cfg` that registers these, selects the Compatibility renderer and shows the game's own icon
    (`res://misc/icon1.png`, already in its pack) while the engine starts.

## SD layout

```
sdmc:/switch/buckshot_roulette/
  buckshot_roulette.nro
  buckshot_roulette.pck   built from your Steam copy
  nx_settings.cfg         port menu settings (saved when the menu closes)
  nx_bench.txt            DEV performance test results, one block per run (date, place, settings)
  nx_patch.pck            optional: newer port scripts, loaded over the main pack
  nx_debug.txt            optional (any content): extra [nx] log lines (slow frames, preload, lights)
  nx_env.txt              optional: NAME=VALUE lines set as environment variables before the graphics driver starts
                          (Mesa/Zink/NVK debug knobs)
  userdata/               the game's saves
  godot_log.txt           last run's log
```

## Port menu (+)

L / R switch tabs, D-pad moves, A selects.

- **GRAPHICS**:
  - 30 fps lock
  - 3D render scale (default 0.7)
  - dynamic resolution (off by default; between the lowest 3D scale, default 0.6, and 1.0)
  - sharpening
  - lights per object (default 6, applied after a restart): the renderer keeps the brightest lights on each object
  - low lighting quality: no specular shine (no measurable gain on the Switch so far)
  - fps overlay (fps, average frame time, slowest frame in the last half second, 3D resolution)
- **DEV**: live switches for measuring performance (watch the fps overlay while flipping them):
  - skip faint lights: drop lights fainter than N% of the brightest light on the same object
  - depth prepass on/off
  - anisotropic filtering off / 2x / 4x (game default) / 8x / 16x
  - the game's retro screen filters on/off (changes the look a lot: for measuring only)
  - merge screen filters (on by default): the game's two full-screen passes (color grading + posterization) in one
  - run performance test here: about a minute at the current spot, each setting measured on its own, results on
    screen and appended to `nx_bench.txt`
  - prepare shaders again on next start
- **CONTROLS**: swap + and - (on: + opens this menu, - is the game's pause/exit; the engine swaps the buttons),
  left stick moves the selection like the D-pad (the game's own controller mode: D-pad / A / B / X / +),
  plus a controls overview.
- **SOUND**: volume per audio bus.
- **CHEATS**:
  - show the shells
  - spawn an item or fill your side
  - restore health, put the dealer down to 1
  - set the next shell, or make every shell live
  - game speed, double damage, handcuff the dealer

## Shader warm-up

On the first start, `nx/NxWarmup.gd` reads the game's scenes as data (no game code runs), collects every mesh surface,
skinned mesh, particle system and screen shader, and draws them off screen: with and without a light, once per
distinct environment setup (fog, sky), because the renderer compiles a separate variant for each. Godot's shader cache
(`userdata`) and Mesa's (`sdmc:/switch/.mesa_shader_cache`) keep the result. It runs again only when the engine
binary, "lights per object" or "low lighting quality" change, or after DEV > "Prepare shaders again on next start".

## Scene loading

The game loads each scene on the main thread when it switches (`change_scene_to_file`), a long black screen from the
SD card. `nx/NxPreload.gd` loads the scenes the game can go to next on a worker thread while the current one runs
(menu: the game scene; game: death, heaven and win screens...), so the switch finds them in memory. After "Start" a
"Loading..." text shows for whatever wait is left.

## Performance

Measured on a Switch OLED, handheld, with the DEV performance test (frames are capped at 60):

- The CPU is not the limit: with 3D switched off a frame takes under 16.7 ms. The cost is the GPU's pixel work: half
  the 3D resolution is twice as fast.
- The depth prepass cost 25-40% (table 66.7 -> 40.3 ms, corridor 68.5 -> 51.4 ms at 3D scale 1.0): it is off by
  default since 2.0.0.
- Defaults for a steady 30 on stock clocks: 30 fps lock, 3D scale 0.7, dynamic resolution off, depth prepass off.
- First start: "Preparing shaders" (about 2.5 minutes the very first time, mostly reading the scenes from the SD card).
- TV: docked play (1080p) costs the same as handheld (the game renders at 960x540 either way); not tested much.

## Building

You need:

- Godot 4.1.1-stable in `godot/`, with the engine patch applied:
  `git clone --depth 1 --branch 4.1.1-stable https://github.com/godotengine/godot.git godot`
  `git -C godot apply ../engine/godot-4.1.1-switch.patch`.
- The nxvk GL package (`make gl` in nxvk, see `nxvk/build_gl.sh`). Then the objcopy step described there, which makes
  `lib/libnvk_gl_hooked.a`. Put the package next to this repo as `nxvk-pkg-gl/`, or set `NXVK_GL_PKG`.

**Linux (no devkitPro install needed):** the build runs inside nxvk's toolchain image (`make image` in nxvk; podman or
docker), which has devkitPro, libexpat and zlib.

```
SCONS_DIR=<dir with the SCons package> tools/build_switch.sh 2.0.0   # out/buckshot_roulette.nro
tools/package_release.sh 2.0.0                                       # dist/BuckshotRouletteNX-2.0.0.zip
```

`ICON=<256x256 jpg>` sets the homebrew-menu icon (default: devkitPro's standard icon). The game's own icon
(`res://misc/icon1.png` in its pack) is game art: use it only for a personal build, never commit or ship it.

`SCONS_DIR` is only needed when the image has no SCons: unpack the SCons wheel from PyPI into a folder and pass it.

**Windows:** devkitPro (devkitA64, libnx, switch-expat) and Python 3 with SCons.

```
cd godot
py -3 -m SCons platform=switch target=template_release      # zink=yes by default
powershell -File ../tools/package_release.ps1 -Version 2.0.0  # dist/BuckshotRouletteNX-2.0.0.zip
```

`zink=no` builds on devkitPro's Mesa nouveau GL instead.

The pack tools (`make_switch_pck.py`, `make_nx_patch.py`, `pck_extract.py`) share `tools/pcklib.py`, which reads and
writes Godot 4 packs (standalone or embedded in an executable); releases ship it next to `make_switch_pck.py`.

`tools/make_nx_patch.py` builds `nx_patch.pck` from `patch/nx`. Copy it next to the NRO to test script changes
without rebuilding the 740 MB pack.

Port history, measurements and dead ends: [NOTES.md](../NOTES.md).

## Licenses

- The port code is GPL-3.0-or-later.
- Godot is MIT. Mesa / nxvk are MIT, with some GPL-2.0-or-later parts. See [LICENSES](../LICENSES).
- Buckshot Roulette is © Mike Klubnika. This port is not affiliated with him.
