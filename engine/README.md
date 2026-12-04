# Engine patches

- `godot-4.1.1-switch.patch`: Godot 4.1.1-stable -> the Switch engine (platform/switch, including the deko3d GL layer
  `platform/switch/dkgl`). Apply with `git apply` on a checkout of tag `4.1.1-stable`.
- `uam-switch.patch`: devkitPro uam (github.com/devkitPro/uam, commit 5a5afc2) -> a static library the deko3d
  renderer links to compile shaders at run time (`source/uam_lib.{h,cpp}`, `switch.cross`). Build it for the Switch
  with meson and the cross file; the engine finds it through `DKGL_PKG` (lib/libuam.a + include/uam_lib.h).

Engine build: `scons platform=switch target=template_release` with `DKGL_PKG` set, or `tools/build_switch.sh` (runs
it in devkitPro's devkitA64 container image; the patched Godot checkout goes in `godot/` or wherever `GODOT_DIR` points).
For a release, build without `ICON`: the NRO then has devkitPro's standard icon, and the pack builder puts each
player's own copy of the game icon on it.
