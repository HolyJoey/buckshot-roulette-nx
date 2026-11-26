# Buckshot Roulette NX — notes

Bring-your-own-copy port: a Switch build of Godot 4.1.1 runs the original game pack.
No game files are committed (`extracted/`, `pck/`, `third_party/` stay local).

## Facts (2026-11-09)
- Game: Godot **4.1.1** (custom build), v2.2.0.6. PCK v2 is embedded in `Buckshot Roulette.exe`
  (starts at 57826816, size 738498644), **not encrypted**, 3572 files.
- Scripts: **195 plain-text `.gd`**, no GDExtension or native libs. Renderer set to **Forward Plus**.
- Only engine change found: **GodotSteam** compiled in. It's used through the `Steam` singleton
  (wrapped by autoload `GlobalSteam` = `res://scripts/Steam.gd`).

## Steps done
1. `tools/pck_extract.py <exe> extracted --raw-pck pck/BuckshotRoulette.pck`
2. `patch/steam_stub/SteamStub.gd`: GDScript stand-in for GodotSteam, offline, with all
   signals/constants/methods the game uses. Registered through `override.cfg`:
   ```
   [autoload]
   Steam="*res://nx/SteamStub.gd"
   ```
3. **Stock official Godot 4.1.1 runs the game to the main menu with no script errors**,
   on both Forward+ (Vulkan) and `--rendering-method gl_compatibility` (OpenGL 3.3).
   So the custom engine only matters for Steam.

## Switch plan
- Add `platform/switch` to Godot 4.1.1 (devkitPro/libnx): EGL window through mesa (`libEGL`,
  `libGLESv2`, `libdrm_nouveau` are installed in portlibs), HID gamepad and touch → InputEventJoypad,
  audout/audren audio driver, threads/semaphores, file access on `sdmc:`. Start with the
  **gl_compatibility** renderer; try Vulkan through `nxvk` later.
- Godot 3.x community Switch ports can serve as a reference for the OS/display layer.
- Data on the SD card: `BuckshotRoulette.pck` + a patch pck containing `nx/SteamStub.gd`, plus
  `override.cfg` (autoload + `rendering/renderer/rendering_method="gl_compatibility"`).
- Disable the multiplayer menu entry, or make it show a "not available" message.

## Switch build (2026-11-09)
- Godot 4.1.1 source in `godot/` (tag 4.1.1-stable) + `platform/switch/` (detect.py, OS, DisplayServer
  with EGL/GLES3 + HID pad/touch, audout audio driver, compat headers, POSIX stubs). Engine patches:
  SConstruct (GNU tools for p=switch), drivers/unix (rlimit, arpa/inet, IPv6 multicast), and a debug
  `[nx]` printf in core/register_core_types.cpp.
- Build: `cd godot; py -3 -m SCons platform=switch target=template_release -j12` (Windows Python + scons).
- Data: `python tools/make_switch_pck.py "<Steam>/Buckshot Roulette.exe" out/buckshot_roulette.pck`.
- SD: `sdmc:/switch/buckshot_roulette/{buckshot_roulette.nro, buckshot_roulette.pck}`; log goes to
  `godot_log.txt` there (or nxlink). Run in full-RAM (title takeover) mode on hardware.
- Eden: `bash tools/run_eden.sh [seconds]`. **Reaches the main menu at 60 fps (OpenGL ES 3.2 Mesa).**
- Not tested on hardware yet (consoles offline). Next: menu text visibility, a virtual mouse cursor
  (the game is mouse-driven; only touch→mouse emulation exists now), docked resolution, perf.

## Renderer decision (2026-11-10): OpenGL
- Builds are exclusive (two Mesa copies clash): default `opengl3=yes` (Compatibility, Mesa GL); `vulkan=yes opengl3=no`
  builds the nxvk/Mobile variant (needs `sdmc:/switch/buckshot_roulette/override.cfg` with `rendering_method="mobile"`).
- OLED, max OC, same spot at the table: **GL 35-45 fps and matches the PC reference**; nxvk/Mobile ~19 fps, wrong image
  (pink blotches, extra mat text/objects lit). Menu: GL 60, nxvk 42. GL docked clocks: 21-29 fps. GPU-bound (fps tracks GPU clock).
- nxvk findings: **Environment fog hangs nxvk** (main scene pass never completes; repro: `tools/make_nxvk_test.py` stage 5).
  Texture uploads, memory layout (VMA dedicated), coherent/flush/cpu_wait/no_zcull flags ruled out.
  Engine debug hooks kept (off unless files exist on SD): `nvk_debug.txt` (NVK_DEBUG), `nx_sync_uploads`, `nx_sync_passes`.
- lsfg (frame gen, as pt-pc) needs Vulkan: later options are Zink over nxvk, or native GL + nxvk only for lsfg/present.
  Only worth it once GL holds a steady 30.
- Profiling: `nx_debug.txt` = `prof` cycles base/halfres/noretro/noshadow/nolight/unshaded/halfmesh at the table (8 s each,
  vsync off) and logs `[nx prof]` lines. `profany` runs it in any scene. Eden caps at 60, so profile on hardware.

## OpenGL tuning and port UI (2026-11-10)
- **3D render scale** added to the GLES3 renderer (4.1 ignored `rendering/scaling_3d/*`): drivers/gles3 RenderSceneBuffersGLES3
  renders the 3D scene into a smaller FBO and blits it up to the render target before 2D/UI is drawn (UI stays 960x540).
- **30 fps lock**: `[nx] swap_interval=2` (eglSwapInterval), set at runtime by the menu.
- Measured, same view, uncapped (ms): scale 1.0/0.9/0.8/0.7 = max OC 26.4/22.5/18.7/15.4, docked 41.5/35.2/29.2/23.9.
  Default: 0.7 + 30 lock (docked: steady 30, GPU ~72%).
- **Minus menu** (patch/nx/NxMenu.gd, "BUCKSHOT ROULETTE NX", L/R tabs): GRAPHICS (lock, dynamic resolution, scale slider,
  fps overlay), SOUND (volume per audio bus), CHEATS (shell reveal, item spawn/fill, health, next/all shells, game speed,
  double damage, cuff dealer). Settings in sdmc:/switch/buckshot_roulette/nx_settings.cfg. Minus = JoyButton BACK (unused by the game).
- **Patch pack**: the engine loads sdmc:/switch/buckshot_roulette/nx_patch.pck after the main pack (replace files), so the port
  scripts can be updated with `python tools/make_nx_patch.py` (~25 KB) instead of the 738 MB pack. Autoload list/override.cfg
  still come from the main pack.
- **Per-object fade** (`GeometryInstance3D.transparency`) is ignored by 4.1 GLES3: blood splatter plane and the "DEALER"/"YOU"
  shot texts never faded. patch/nx/NxCompat.gd maps it to Label3D modulate alpha / StandardMaterial3D albedo alpha.
  GPU particles DO work in 4.1 GLES3 (smoke); the blood is a camera plane, not particles.
- Text server switched to `text_server_adv` (HarfBuzz) after "YOU" rendered as "OU Y" (may have been the unfaded shot text).
- Script check without a console: `Godot_v4.1.1-stable_win64_console.exe --headless --main-pack out/buckshot_roulette.pck
  --check-only --script res://nx/NxMenu.gd` (pack must contain the script; the "Steam not declared" errors are PC-only noise).

## Release renderer: GL on Zink + LSFG frame generation (2026-11-11)
- Default build `zink=yes lsfg=yes`: Godot GL (Compatibility) on nxvk's Zink (Mesa 26.2, GLES 3.2 over NVK), statically
  linked from the nxvk GL package (`make gl`; default location `../nxvk-pkg-gl`, or set `NXVK_GL_PKG`).
  `zink=no` still builds the devkitPro Mesa 20.1 nouveau variant (no frame generation).
- `platform/switch/nx_zink_hook.cpp`: Zink's two Vulkan entry symbols are renamed to `nx_hook_*` with objcopy
  (`libnvk_gl_hooked.a`, see `nxvk/wsi_swapchain_images.sh`), so the hook sees the device, queue, swapchain and presents.
  - No frame generation: FIFO + a sleep before present for the 30 lock (`nx_zink_swap_interval`, from `[nx] swap_interval`).
  - Frame generation: lsfg-vk runs on Zink's own device. Each present copies Zink's image into lsfg's source (1:1 copy at
    720p), records lsfg, writes the generated frame into Zink's image and presents it, then acquires the next image,
    copies the real frame in and presents that. nxvk allows only ONE checked-out swapchain image, which is why the
    generated frame goes into Zink's image first. nxvk WSI changed to 3..5 images.
  - On by default; the menu creates `nx_lsfg_off` to disable. Needs `Lossless.dll` in `sdmc:/switch/buckshot_roulette/`,
    `sdmc:/switch/pt/lsfg/` or the SD root.
- Measured, OLED handheld 720p, docked clocks (GPU 768): table locked 30 with ~98% of generated frames shown, GPU ~70%;
  walkway ~16.5 fps (19 omni lights: Zink/NAK's per-pixel light loop is slow; no-specular +13%, ZINK_DESCRIPTORS=lazy
  no change, an 8-light cap visibly darkens the walls). At max OC the walkway is ~26.
- **NVK diagonal seam**: implicit-LOD `texture()` derivatives are wrong along the shared diagonal of a quad's two
  triangles, giving a dotted line top-left to bottom-right (also seen in the P.T. port). The retro screen shaders read
  SCREEN_TEXTURE with mipmap filtering; `servers/rendering/shader_compiler.cpp` rewrites those reads to `textureLod(.., 0)`
  on Horizon. Ruled out first: the scaled blits, the screen stretch, the canvas vertex array.
- **Multiplayer** is hidden by NxCompat.gd: offline the game only shows "no connection" (after clearing the save), and
  loading `mp_lobby.tscn` crashes on Switch (not investigated).
- Dead ends, removed from the tree: nouveau GL + readback into a private nxvk for LSFG (Mesa 20.1 readback always waits for
  the frame; its EGL has no image/fence-sync extensions and share groups don't share objects); the Vulkan-driver debug
  hooks (fog hang hunt). The `vulkan=yes` (Mobile renderer) path is still in detect.py but unmaintained.

## Frame generation removed, controls (2026-11-24)
- LSFG / Lossless.dll removed completely: `lsfg` build option, lsfg-vk sources, the hook's frame-generation path, the
  extra swapchain image (so the nxvk WSI change is no longer needed: `nxvk/build_gl.sh` builds stock nxvk), the menu toggle
  and `nx_lsfg_off`. The hook now only forces FIFO and paces presents for the 30 lock. Goal: a real steady 30 first.
- `patch/nx/NxControls.gd` (loaded by NxMenu): A/B = left/right click, left stick moves the cursor (speed in the new
  CONTROLS tab), D-pad nudges for fine aim. Settings save when the menu closes (no Save button).
- `[nx perf]`, `[nx slow]`, `[nx lights]` log lines only when `nx_debug.txt` exists (SD writes can hitch).
- `build_pack.sh` for Linux / macOS / Steam Deck (finds the Linux Steam build too: same PCK, 3572 files, v2.2.0.6).
- The game has its own controller mode (ControllerManager, dynamicallySwappingDevice): ui_accept = Switch A, ui_cancel = B,
  reset = X, exit game = +, D-pad navigates, free look = ZL axis. The left stick was unbound: NxControls maps it to D-pad.
- Stretch mode is `viewport` 960x540: everything renders at 960x540 and is scaled to the screen, so docked (1080p) and
  handheld (720p) cost the same. A runtime dock/undock resolution switch (crop of a 1080p buffer) was tried and dropped:
  no gain, and the system scaler already handles a mode change.
- **Lights per object**: 4.1 GLES3 `pair_light_instances` kept the first `max_lights_per_object` lights in pairing order,
  which is why a lower cap darkened walls. Now every paired light is a candidate: the distance falloff (the shader's
  formula at the instance AABB) is stored at pairing, and each frame the brightest (falloff x current energy x color)
  are picked, so lights the game fades stay ranked right (code review finding: ranking only at pairing went stale). Default cap 6 (override.cfg; menu 4..8, read by the display server from nx_settings.cfg at startup).
  PC check (stock 4.1.1 vs patched, llvmpipe, 12 frozen intro camera views, RMSE vs all lights): stock cap 4 mean 0.040 /
  worst 0.107 (walls go black), sorted caps 4..8 within the patched build's run-to-run noise (0.020 / 0.040), cap 6 best.
- **Low lighting quality** (menu): BaseMaterial3D specular_mode DISABLED (shader variant without the specular term).
- **DEV tab** (live): GLES3 polls `nx/light_threshold`, `nx/depth_prepass`, `nx/anisotropy` once per frame
  (`_nx_poll_settings` in rasterizer_scene_gles3.cpp; anisotropy changes reset every texture's cached sampler state).
  The light threshold trims each instance's sorted light list at render time, so it needs no re-pairing. Far cull
  (visibility_range_end on objects < 0.5 m) and the screen-filter switch live in NxCompat.gd. PC check, corridor view,
  llvmpipe, ms (noise ~5%): baseline 86-89, filters off 78.7 (-10%, look changes completely), depth prepass off 96.9
  (slower here), far cull 10 m 318 -> 203 draw calls, light threshold 10% and anisotropy off no change in this view.
  Real numbers need hardware.
- **Merged screen filters** (NxCompat, on by default): only 2 of the 5 post layers render in play, "opengl post
  processing" (vignette.gdshader: brightness/contrast/saturation/tint, blend_mix) and "posterization test" (7 levels,
  asks for a mipmapped screen texture); color precision, dithering and B&W (greyscale death) are hidden. The vignette
  material gets a merged shader (same uniform names, so the game's brightness animations still drive it); the
  posterization BackBufferCopy is disabled and its rect hidden while merged. PC, paused frozen frame: 84 vs 89 ms.
  Exactness: vignette part identical when the alpha blend is emulated (screen alpha is 0 on a few pixels); the
  posterization rect covers the top pixel row and the vignette rect not, so the merged rect is grown 4 units up and
  the shader skips the vignette on that row. Left: 0.84% of pixels one posterization step off at color boundaries
  (the original pass samples between rows/through a >8-bit buffer; rounding to 10 bit halves it, not applied since
  the Switch's render target format is unverified).
- **Shader warm-up** (NxWarmup.gd): SceneState walk of menu/main/death/heaven/win (+ nested scenes and script
  resources such as the item definitions): 862 surfaces, 13 canvas shaders, 6 particle systems, 2 environment setups.
  Drawn in a SubViewport, 64 per batch on an 8x8 grid inside the view (culled objects are not compiled). The scene
  shader specializes on DISABLE_LIGHTMAP/DIRECTIONAL/OMNI/SPOT, DISABLE_FOG, USE_RADIANCE_MAP: the first version only
  used the menu Environment (fog on) and the game then still compiled 0x1a/0x1e (fog off); one pass per distinct
  fog/sky setup fixed it. Skinned meshes get a stand-in Skeleton3D (skeleton shader variants). PC, fresh caches,
  llvmpipe, menu -> start -> bathroom -> corridor: without 5.0 s load + 2.1/1.4/0.3 s stutters; with warm-up (37 s)
  2.2 s + 0.9 s and 0 shader compiles after the start; fully cached reference 2.0 s + 0.6/0.25 s. Godot 4.1 GLES3
  already saves on-demand specializations (`_version_bind_shader` -> `_save_to_cache`).
- Checks: cppcheck (port code: no warnings; the 13 "errors" are known false positives in Godot core templates) and a
  code review (10 findings, 9 fixed: warm-up nodes mistaken for game filter layers, filter visibility overwritten,
  canvas warm-up grid off screen, stale light ranking, relative paths in build_pack.sh, exec bit in Windows zips,
  vignette rect captured too early, unbounded tracking tables; "Linux build has a separate .pck" was false).
- **Background scene loading** (NxPreload.gd): ResourceLoader.load_threaded_request for the next scenes of the running
  one (from the game's change_scene_to_file calls), results kept until the switch. PC, warm caches, menu 8 s then
  Start: freeze after the 4 s "snap" animation 2.0 s -> 0.8-1.0 s (left: instantiating + first frame). "Loading..."
  label is shown 3.8 s after the Start button's is_pressed (drawn before the main thread blocks). Warm-up v2: the
  screen comes up before the menu's 3D (root.disable_3d while preparing), progress while reading scenes, OLED-visible bar.
- **Godot 4.1 bug fixed**: GLES3 `texture_owner` was the only non-thread-safe RID_Owner. RenderingServer allocates
  texture RIDs on the calling thread (FUNCRIDTEX: texture_allocate, then initialize on the server thread), so background
  loading raced the main thread: "Attempting to initialize the wrong RID", "!texture". Now RID_Owner<Texture, true>;
  3 runs with preload: no errors. Anisotropy changes use a filter epoch instead of walking all textures.
- **+/- swap** in DisplayServerSwitch::_poll_joypad (nx/swap_plus_minus, default on): the menu still listens to BACK.
  Per-frame ProjectSettings reads go through has_setting first (a missing setting prints a warning every call).
- **DEV performance test** (NxBench.gd): vsync off, per config settle (>= 1.5 s and 1 s without a >200 ms frame, max
  15 s) then 5 s; base, scale 0.5, no 3D (CPU/2D floor), each DEV switch. Appends to nx_bench.txt with settings.
- **"Hide small objects beyond" removed**: it hid the life display (playtest). Of the 272 small (< 0.5 m) objects in
  main, 165 are referenced directly by game scripts (symbols, shells, items, interaction), 63 sit in small groups the
  game controls, 32 are text, 8 screens/lights: excluding those left 4 objects. The earlier 318 -> 203 draw calls
  came from hiding exactly what the game needs.
- **Touch fix**: the game picks the 3D object under the cursor in _process (MouseRaycast) and a click acts on that
  (InteractionManager), so Godot's touch->mouse emulation (press at the finger, no motion first) hit nothing on the
  first tap. PC check in the bathroom: click without hover = door stays shut, move + 2 frames + click = door opens.
  DisplayServerSwitch::_poll_touch now moves the mouse on touch-down and holds the press back 2 polls (quick taps
  deliver press then release; other fingers ignored meanwhile). UI was never affected (Controls use the click position).
- **Controller audit**: the game's own controller mode carries single player (menu -> Start, bathroom door, backroom
  door driven with D-pad/A only on PC). Free look / right click are multiplayer-only, so ZL does nothing in single
  player (CONTROLS help no longer claims "ZL look"). Fixed: the hidden port menu could hold GUI focus at startup
  (first D-pad press went to an invisible checkbox); _focus_tab now only runs while the menu is open.
- **First Switch benchmark (2026-11-24, handheld, 3D scale 1.0)**: table base 66.7 ms; scale 0.5 33.3 ms; no 3D
  16.7 ms (60 cap: not CPU bound); prepass off 40.3 ms. Corridor: base 68.5, prepass off 51.4, scale 0.5 33.3; low
  lighting, faint lights, anisotropy, filters: no measurable change. => pixel/GPU bound, and the depth prepass costs
  25-40% on NVK/Zink: now off by default (saved as dev/depth_prepass_v2). Bench adds scale 0.7 (+ prepass off).
- **Bug shipped once**: a comment pasted mid-line in NxWarmup.key() swallowed the array; the script failed to compile,
  so no warm-up and (it waited for the warm-up) no preload / "Loading..." on the Switch, plus add_child(null). Godot's
  `--check-only --script` printed nothing for it. Now: a loader check that reload()s every script and asks
  can_instantiate() (caught the broken line), NxMenu starts preload even if the warm-up script is unusable, and the
  PC flow test runs the real path (warm-up not skipped).
- **Environment adjustments (tried, dropped)**: the game's Environments use brightness/contrast/saturation (main 1.49 /
  0.80 / 0.26; menu 1.49/0.95/0.36; heaven 1.26/1.46/0.26; the ending sets 5.68/1.3/0.26), which 4.1 GLES3 ignores.
  Reproducing Forward+'s apply_bcs in the merged pass made it worse: reference shots (stock 4.1.1 Forward+ on lavapipe)
  are brighter than GLES3 in the menu (mean R 22.9 vs 18.6) but darker in the corridor (27.7 vs 43.1), so no global
  post correction can match; the gap is the lighting pipeline (linear + ACES vs sRGB), not a filter.
- **2.0.0 cleanup**: removed NxDebug.gd (render-debug strips + old profiler; the DEV tab and benchmark replace it), the
  menu's "open after 10 s" test aid, NxCursor's perf log (duplicate of the slow-frame log), tools/make_nxvk_test.py +
  tools/nxvk_test (fog-hang dead end), tools/run_eden.sh (author's Windows paths), release_assets/br.nacp (generated;
  now out/br.nacp) and the unmaintained Vulkan/Mobile engine path (vulkan_context_switch.*, VULKAN_ENABLED blocks,
  detect.py branch, drivers/vulkan/SCsub change). Engine patch 2566 -> 2375 lines. Boot splash: the game's own icon.
  README/ADVANCED controls rewritten (they described an early A/B-click design that never shipped).
- **Code quality pass (Sonar-style)**: NxMenu.gd 761 -> 650 lines (`_build_ui` 189 lines -> one builder per tab;
  cheat logic moved to NxCheats.gd, returning messages instead of writing the menu's label), NxWarmup's state machine
  uses named stages with one function per stage (`_process` 64 -> 20 lines) and `_walk_scene` nesting 6 -> 3,
  NxCompat's filter merge split into start/stop/follow. PCK reading/writing (duplicated in 3 tools) is now
  tools/pcklib.py; the game pack and patch pack it writes are byte-identical to before. Longest function now 47 lines.
- Linux tooling: `tools/build_switch.sh` (engine + NRO in nxvk's podman image), `tools/package_release.sh`.

## Release packaging
- `tools/package_release.ps1` builds `dist/BuckshotRouletteNX-<ver>.zip`: `switch/buckshot_roulette/buckshot_roulette.nro`,
  `build_pack.bat` + `pc/` (pack builder and the port scripts), README, LICENSES. Users build the game pack themselves.
- Engine changes live on branch `switch-port` of `godot/` (on top of tag 4.1.1-stable), exported to
  `engine/godot-4.1.1-switch.patch`. Re-export after engine changes:
  `git -C godot diff 4.1.1-stable switch-port --binary > engine/godot-4.1.1-switch.patch`.
