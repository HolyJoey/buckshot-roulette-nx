#!/usr/bin/env python3
"""Build the Switch data pack from the user's own Steam copy.

Reads the PCK embedded in "Buckshot Roulette.exe" and writes a new PCK that contains every
original file plus:
  res://nx/SteamStub.gd     offline stand-in for the GodotSteam singleton
  res://override.cfg        registers the stub as autoload "Steam" and selects the GLES3 renderer (the boot screen is
                            the game's own: res://misc/CR White splash.png, as on PC)

  res://nx/*.gd              the port's scripts (menu, cursor, renderer workarounds)

usage: make_switch_pck.py "<...>/Buckshot Roulette.exe" out/buckshot_roulette.pck
       make_switch_pck.py --manifest <dir>   writes <dir>/manifest.json and <dir>/files/ for the website's
                                             in-browser pack builder (site/app.js), from the same lists as here
"""
import glob, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # pcklib.py sits next to this script (also when run with python -I)
from pcklib import read_pck, write_pck  # noqa: E402
# repo layout: tools/ next to patch/; release layout: patch/ next to this script
PATCH = next(p for p in (os.path.join(HERE, "patch"), os.path.join(HERE, "..", "patch")) if os.path.isdir(p))
STUB = os.path.join(PATCH, "steam_stub", "SteamStub.gd")

OVERRIDE = b"""[autoload]

Steam="*res://nx/SteamStub.gd"
NxCursor="*res://nx/NxCursor.gd"
NxMenu="*res://nx/NxMenu.gd"
NxRefShot="*res://nx/NxRefShot.gd"

[rendering]

scaling_3d/mode=0
scaling_3d/scale=0.7
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
lights_and_shadows/directional_shadow/size=2048
lights_and_shadows/positional_shadow/atlas_size=2048
limits/opengl/max_lights_per_object=6

[nx]

swap_interval=2

[display]

window/size/mode=3
"""


# Edits to the game's own scripts, made while the pack is built from the player's copy (no game code ships with the port).
# The game's PC OpenGL mode compensates for Godot 4.1's Compatibility renderer (an extra colour filter, halved lamps, a
# swapped table lamp, hidden objects). The Switch engine renders like Forward+ instead (environment adjustments, a
# linear-light 3D image, lamps that cast shadows on PC dimmed), so the game runs its normal (Vulkan) setup.
SCRIPT_EDITS = {
    # No clipboard on a Switch: "copy lobby ID" shows the lobby code in the game's message line instead.
    "res://multiplayer/scripts/MP_LobbyManager.gd": [
        (b'Console_Copypaste(tr("MP_UI LOBBY ID MESSAGE COPIED"))',
         b'Console_Copypaste(str(GlobalSteam.LOBBY_ID)) # Switch port: show the code (make_switch_pck.py)'),
    ],
    "res://scripts/PipelineManager.gd": [
        (b"GlobalVariables.using_gl = !is_instance_valid(RenderingServer.get_rendering_device())",
         b"GlobalVariables.using_gl = false # Switch port: rendered like Forward+ (see make_switch_pck.py)"),
    ],
}


def port_files():
    """{res:// path: bytes} of everything the port adds to the pack."""
    extra = {"res://nx/SteamStub.gd": open(STUB, "rb").read(),
             "res://nx/SteamNet.gd": open(os.path.join(os.path.dirname(STUB), "SteamNet.gd"), "rb").read()}
    for p in sorted(glob.glob(os.path.join(PATCH, "nx", "*.gd"))):
        extra["res://nx/" + os.path.basename(p)] = open(p, "rb").read()
    extra["res://override.cfg"] = OVERRIDE
    return extra


def write_manifest(out_dir):
    import json
    files_dir = os.path.join(out_dir, "files")
    os.makedirs(files_dir, exist_ok=True)
    extra = {}
    for path, data in port_files().items():
        name = path[len("res://"):].replace("/", "__")
        with open(os.path.join(files_dir, name), "wb") as f:
            f.write(data)
        extra[path] = "files/" + name
    edits = {path: [[a.decode(), b.decode()] for a, b in pairs] for path, pairs in SCRIPT_EDITS.items()}
    with open(os.path.join(out_dir, "manifest.json"), "w") as f:
        json.dump({"extra": extra, "edits": edits, "check": "res://scripts/MenuManager.gd"}, f, indent=1)
    print("wrote %s (%d files)" % (os.path.join(out_dir, "manifest.json"), len(extra)))


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--manifest":
        write_manifest(sys.argv[2])
        return
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    extra = port_files()

    with open(src, "rb") as f:
        version, entries = read_pck(f)
        if not any(e.path == "res://scripts/MenuManager.gd" for e in entries):
            sys.exit("this does not look like Buckshot Roulette's game data")
        print("read %d files from %s" % (len(entries), src))
        for e in entries:
            if e.path in SCRIPT_EDITS:
                f.seek(e.offset)
                code = f.read(e.size)
                for a, b in SCRIPT_EDITS[e.path]:
                    if a not in code:
                        sys.exit("unexpected game version: %s has changed" % e.path)
                    code = code.replace(a, b)
                extra[e.path] = code
        items = [(e.path, (f, e.offset, e.size, e.md5)) for e in entries if e.path not in extra]
        items += list(extra.items())
        count = write_pck(dst, version[1:], items)
    print("wrote %s (%d files)" % (dst, count))


if __name__ == "__main__":
    main()
