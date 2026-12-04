# Buckshot Roulette NX: advanced notes

## How it works

The game is a Godot 4.1.1 project with plain-text GDScript and no native plugins except GodotSteam. So the port is a
Switch build of Godot 4.1.1 that runs the game's own pack:

- `engine/godot-4.1.1-switch.patch` adds `platform/switch` to Godot 4.1.1-stable (libnx OS layer, display server,
  Joy-Con/touch input and a virtual mouse, audout audio) plus a few renderer changes.
- Rendering uses Godot's **Compatibility (OpenGL ES 3)** renderer on **dkgl** (`platform/switch/dkgl`): the part of
  OpenGL ES 3.0 and EGL that Godot uses, implemented on **deko3d**, the Switch's native GPU API.
  - Shaders: Godot's GLSL ES is converted to the GLSL that [uam](https://github.com/devkitPro/uam) takes and compiled on
    the console, with uam linked in as a library (`engine/uam-switch.patch`). Compiled programs are cached in
    `userdata/shader_cache/dkgl`.
  - Transform feedback (used for skinning, blend shapes and GPU particles) does not exist in deko3d; dkgl runs those
    shaders as compute.
  - Up to three frames in flight; resources freed while the GPU may still use them are released once it is done.
- The game has its own controller mode (D-pad / A / B / X) and mouse mode; the engine adds a virtual mouse (right
  stick, ZR, touch) and swaps + and - so + opens the port menu.
- The 3D scene can render at a lower scale and is upscaled with a CAS sharpening pass; the UI stays sharp.
- `tools/make_switch_pck.py` (run by `build_pack.bat` / `build_pack.sh`) copies the game pack out of the Windows or
  Linux Steam build and adds:
  - `nx/SteamStub.gd`: a stand-in for the `Steam` singleton; multiplayer lobbies and P2P messages run over
    `nx/SteamNet.gd` (UDP between the players: STUN for the internet address, UPnP, hole punching, reliable ordered
    messages split into datagram-sized pieces, the host as hub; lobby codes = the host's address as 18 digits);
  - `nx/NxMenu.gd`: the port menu (+); it loads the scripts below;
  - `nx/NxCursor.gd`: draws the game's cursor;
  - `nx/NxCompat.gd`: renderer workarounds (per-object fade, dark lights, merged screen filters, the shotgun smoke
    drawn unlit) and the multiplayer user picker;
  - `nx/NxControls.gd`: the left stick works like the D-pad in the game's controller mode, and a lost controller
    selection is put back on the current phase's button (single player and multiplayer);
  - `nx/NxWarmup.gd`: the first-start shader warm-up;
  - `nx/NxPreload.gd`: background scene loading and the "Loading..." text;
  - an `override.cfg` that registers these and selects the Compatibility renderer.

## Building the pack offline

The [builder website](https://holyjoey.github.io/buckshot-roulette-nx/) is the easy way. The same pack can be built
with the scripts from the release (needs [Python 3](https://www.python.org/downloads/)):

1. Download `BuckshotRouletteNX-1.0.0.zip` from the
   [latest release](https://github.com/HolyJoey/buckshot-roulette-nx/releases/latest) and extract it on your PC.
2. Build the game pack from your Steam copy. This also puts the game's own icon on the Switch program.
   - Windows: run `build_pack.bat`. If the game is not in the default Steam folder, drag `Buckshot Roulette.exe` onto
     it.
   - Linux / macOS / Steam Deck: run `sh build_pack.sh`, or `sh build_pack.sh "/path/to/Buckshot Roulette.exe"`
     (the Linux Steam build works too: `.../Buckshot Roulette_linux/Buckshot Roulette.x86_64`).
3. Copy the `switch` folder to the root of your SD card, then continue at step 4 of the README's install.

## SD layout

```
sdmc:/switch/buckshot_roulette/
  buckshot_roulette.nro
  buckshot_roulette.pck   built from your Steam copy
  nx_settings.cfg         port menu settings (saved when the menu closes, if one changed)
  nx_patch.pck            optional: newer port scripts, loaded over the main pack
  nx_debug.txt            optional (any content): extra [nx] log lines (slow frames, preload, lights)
  nx_env.txt              optional: NAME=VALUE lines set as environment variables at start (dkgl test switches:
                          DKGL_SELFTEST, DKGL_STATS, DKGL_CAPTURE, DKGL_CAPTURE_RESIZE)
  userdata/               the game's saves and the shader cache
  godot_log.txt           last run's log
```

## Port menu (+)

L / R switch tabs, D-pad moves, A selects. It pauses the game in single player only (pausing one side of an
online match would stall it). Only settings a Switch needs are here; the rest is the game's own OPTIONS, where the
port hides the PC-only choices (windowed/fullscreen, and controller or mouse: the port switches by itself).

- **GRAPHICS**:
  - 30 fps lock (on by default)
  - 3D render scale (default 100 %)
  - dynamic resolution (off by default; between the lowest 3D scale, default 75 %, and 100 %). Meant for playing
    without the 30 lock. A step down that does not make frames faster (where the CPU, not the GPU, is the limit) is
    undone, and no step down is tried for 30 s.
  - sharpening
  - low lighting quality (on by default): no specular shine, noticeably faster in lamp-lit rooms
  - fps overlay (fps, average frame time, slowest frame in the last half second, 3D resolution)
- **CONTROLS**: swap + and - (on: + opens this menu, - is the game's pause/exit; the engine swaps the buttons),
  left stick moves the selection like the D-pad (the game's own controller mode: D-pad / A / B / X / +),
  plus a controls overview.
- **ONLINE**: the multiplayer name and "Choose user", this player's own multiplayer code, "let a player in with their
  code" for a host whose router does not open the port by itself, and "My router forwards port 41950".

Fixed renderer settings (measured on the Switch; no switch for them in the menu): 6 lights per object (the renderer
keeps the brightest ones on each object), depth prepass on, 4x anisotropic filtering (the game's own), the game's
two screen filters merged into one pass (same picture).

## Multiplayer

`nx/SteamNet.gd` (the same file in the Switch pack and in the PC crossplay mod) carries the game's lobby and P2P
calls over UDP:
- Ports: UDP 41950 for the game (41951/41952 or any free port if taken), UDP 41949 for lobby announcements on the
  local network.
- A lobby code is the host's public address (from STUN) packed into 18 digits. The host asks its router to forward
  the port (UPnP); "let a player in" sends to the joining player's address so both routers open (hole punching).
- "My router forwards port 41950" (Switch: + > ONLINE, PC mod: F9, stored in `user://nx_multiplayer.cfg`): codes
  carry the socket's own port instead of the STUN port, for a port forwarded by hand on a router that gives outgoing
  packets another port.
- LAN: the host announces its lobby every second by broadcast; SEARCH FOR LOBBIES also asks "who hosts?" and hosts
  answer straight to the asking player, for networks that drop broadcasts to the announcement port.
- Messages are reliable and ordered (resent every 200 ms), split into pieces of 1100 bytes; the host relays between
  players. A player silent for 90 s counts as gone (a Switch loading a scene does not answer for a while).
- All socket calls run on their own thread (a Switch socket call sometimes takes 30-250 ms, which stalled frames); it
  polls every 3 ms while something is going on and every 30 ms otherwise.
- A failed join says why (not a lobby code, no network, the host did not answer) instead of the game's "lobby no
  longer exists".
- Player name: on the Switch, a user's nickname. Started from the homebrew menu the game is usually not told which
  user is playing, so the first visit to the multiplayer lobby opens the system's user picker
  (`OS.execute("nx:select-user")` in the engine) and the choice is kept (`picked` in `nx_multiplayer.cfg`;
  + > ONLINE > Choose user changes it). When the game was started with a user, the engine reads that one at start
  (`nx/profile_name`) and there is no picker. "Player 1234" when neither works; a name typed into
  `nx_multiplayer.cfg` by hand wins. PC mod: the Steam name.
- PC mod: `mods/pc_crossplay/nx_crossplay/NxCrossplay.gd` rewrites `Steam.` to `NxSteam.` in the game's multiplayer
  scripts at start-up (only in CROSSPLAY mode; the mode is stored in `nx_crossplay/settings.cfg` in the game's user
  folder) and adds the MULTIPLAYER: CROSSPLAY / STEAM line to the main menu. The release zip has no installer: the
  player copies `game folder/override.cfg` and `user folder/nx_crossplay/` by hand (README.txt in the zip).

## Status Monitor

`platform/switch/nx_saltynx.cpp` publishes the frame rate in SaltyNX's shared memory in the format of SaltyNX's
NX-FPS plugin (which cannot see this game: it hooks NVN/EGL/Vulkan presents, the port draws with deko3d). Without
SaltyNX it does nothing.

SaltyNX normally reaches games by injecting itself before their code runs; homebrew is started differently, so the
port connects to SaltyNX's `SaltySD` port itself at start-up. An application may hold only one session of its own
on a named port and libnx's `sm:` session already uses it, so the port closes `sm:` for a moment, asks SaltyNX for
the shared memory, ends that session and opens `sm:` again. Status Monitor looks for a running game when its overlay
opens, so open it after the game has started.

## Shader warm-up

On the first start, `nx/NxWarmup.gd` reads the game's scenes as data (no game code runs), collects every mesh surface,
skinned mesh, particle system and screen shader, and draws them off screen: with and without a light, once per
distinct environment setup (fog, sky), because the renderer compiles a separate variant for each. What the multiplayer
scenes draw gets extra passes with the match's environment and its light types (directional with the moon's cull
mask and without it, omni, spot), each surface on its layers from the scene, so the variants the match uses are
ready. Particles stay a few frames (they are drawn only once processed), the unlit shotgun smoke is drawn too, and
skies that scripts swap in (the multiplayer ending's) get a pass of their own. The compiled programs stay in the
shader cache (`userdata`). It runs again only when the engine binary, the shader compiler version, the warm-up itself
or "low lighting quality" change (delete `userdata/shader_cache` to force it).

## Renderer fixes

Godot 4.1's Compatibility renderer, which the Switch renderer is built on, differs from Forward+ (what the game uses on
PC) in ways the engine patch corrects:
- Light cull masks: an object added or moved was lit by every lamp around it, whatever the lamp's cull mask, and
  directional lights ignored their mask altogether. In the multiplayer match the outside moon and two strong blue
  club lamps lit the table, the shells and the shotgun. The masks now apply in both cases.
- No shadows: lamps that cast shadows on PC are dimmed to 0.95 of their energy, which matches Forward+ at both tables,
  in the bathroom and on the club walkway (measured with the same views in both renderers).
- The multiplayer lobby's VHS filter takes `pow()` of a slightly negative number for 1.5 s of every 3 s. PC drivers
  return the cube; the Switch's GPU returns NaN and the whole screen went black. The pack builder writes the cube out
  (`make_switch_pck.py`, `vhs_shader.gdshader`). The same filter's output is 1.5x brighter: the green lobby text was
  hard to read, OLED screens especially.
- The multiplayer ending's sky was a dark night sky instead of a blue day. Its environment dims the sky to 26 % and
  brightens the whole image again with the environment adjustments. The OpenGL renderer applied the 26 % before
  converting the sky to linear light (leaving about 5 %) and left the adjustments off the sky. The visible sky now
  converts first and gets the adjustments (`sky.glsl`); the radiance map that lights the scene is unchanged.
- That sky's clouds are value noise hashed with 32-bit integer overflow; on the Switch they came out as scattered
  blotches. The pack builder swaps in a float hash, and writes the moon's `pow()` of a possibly negative number as a
  product (`make_switch_pck.py`, `mp_shader_sky.gdshader`).

## Scene loading

The game loads each scene on the main thread when it switches (`change_scene_to_file`), a long black screen from the
SD card. `nx/NxPreload.gd` loads the scenes the game can go to next on a worker thread while the current one runs
(menu: the game scene; game: death, heaven and win screens...), so the switch finds them in memory. After "Start" a
"Loading..." text shows for whatever wait is left.

## Performance

Measured on a Switch OLED, handheld, stock clocks (CPU about 1 GHz, GPU 307 MHz, no overclock), 3D scale 100 %,
30 fps lock off:

- 60 fps in the bathroom, 50-57 fps at the table (short hitches of 50-80 ms now and then), about 52 fps in the closest view of the waiver, 53 fps in the
  corridor with low lighting quality (36 without).
- So the default 30 fps lock holds at full 3D resolution. Without the lock, dynamic resolution keeps the frame rate
  up where the game gets heavy.
- First start: "Preparing shaders" for about 2 minutes (once per install of a new NRO; measured 88-98 s).

## Building

You need:

- Godot 4.1.1-stable in `godot/` (or anywhere, with `GODOT_DIR` pointing at it), with the engine patch applied:
  `git clone --depth 1 --branch 4.1.1-stable https://github.com/godotengine/godot.git godot`
  `git -C godot apply ../engine/godot-4.1.1-switch.patch`
- uam built as a library (see [engine/README.md](../engine/README.md)), in a folder with `lib/libuam.a` and
  `include/uam_lib.h`: next to this repo as `deko-pkg/`, or set `DKGL_PKG`. With devkitPro's tools and meson:

  ```
  git clone https://github.com/devkitPro/uam && cd uam && git checkout 5a5afc2
  git apply ../engine/uam-switch.patch
  /opt/devkitpro/meson-cross.sh switch switch.cross build-switch -Doptimization=2
  ninja -C build-switch libuam.a
  mkdir -p ../deko-pkg/lib ../deko-pkg/include
  cp build-switch/libuam.a ../deko-pkg/lib/ && cp source/uam_lib.h ../deko-pkg/include/
  ```

**Linux (no devkitPro install needed):** the engine build runs inside devkitPro's `devkitpro/devkita64` image
(podman or docker), which has devkitA64, libnx and deko3d.

```
SCONS_DIR=<dir with the SCons package> tools/build_switch.sh   # out/buckshot_roulette.nro
tools/package_release.sh                                       # dist/BuckshotRouletteNX-1.0.0.zip
```

`SCONS_DIR`: the image has no SCons; unpack the SCons wheel from PyPI into a folder and pass it.

`ICON=<256x256 jpg>` sets the homebrew-menu icon (default: devkitPro's standard icon). The game's own icon
(`res://misc/icon1.png` in its pack) is game art: use it only for a personal build, never commit or ship it. Build
release NROs without `ICON`.

**Windows:** devkitPro (devkitA64, libnx, deko3d) and Python 3 with SCons.

```
cd godot
set DKGL_PKG=<path to deko-pkg>
py -3 -m SCons platform=switch target=template_release
powershell -File ../tools/package_release.ps1               # dist/BuckshotRouletteNX-1.0.0.zip
```

The pack tools (`make_switch_pck.py`, `make_nx_patch.py`, `pck_extract.py`) share `tools/pcklib.py`, which reads and
writes Godot 4 packs (standalone or embedded in an executable); releases ship it next to `make_switch_pck.py`.

`tools/make_nx_patch.py` builds `nx_patch.pck` from `patch/nx` and `patch/steam_stub`. Copy it next to the NRO to test script changes
without rebuilding the whole pack.

The release NRO carries no game art. `tools/nro_icon.py` (called by `make_switch_pck.py --icon-nro`, so by
`build_pack.bat` / `build_pack.sh`) takes the game's own icon (`res://misc/icon1.png`) from the player's game data,
scales it to the 256x256 JPEG the homebrew menu shows and stores it in the NRO's asset section (plain Python).

The builder website is `site/` (`index.html`, `app.js`): the same pack as `make_switch_pck.py`, byte for byte, built
in the browser from the player's file (nothing is uploaded), with the icon put on the NRO and both in one zip.
`tools/publish_site.sh <release NRO> <version>` adds `manifest.json` and the port's files (from
`make_switch_pck.py --manifest`) and the NRO, and pushes it all to the `gh-pages` branch; run it for every release.
With `--local <dir>` it only assembles the site, to test it with `python3 -m http.server`.

## Licenses

- The port code is GPL-3.0-or-later.
- Godot is MIT; deko3d is zlib; uam is zlib with Mesa's licenses (mostly MIT) for its Mesa parts. See
  [LICENSES](../LICENSES/README.txt).
- Buckshot Roulette is © Mike Klubnika. This port is not affiliated with him.
