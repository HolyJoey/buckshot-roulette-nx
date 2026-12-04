#!/usr/bin/env python3
"""Build the Switch data pack from the user's own Steam copy.

Reads the PCK embedded in "Buckshot Roulette.exe" and writes a new PCK that contains every
original file plus:
  res://nx/SteamStub.gd     offline stand-in for the GodotSteam singleton
  res://override.cfg        registers the stub as autoload "Steam" and selects the GLES3 renderer (the boot screen is
                            the game's own: res://misc/CR White splash.png, as on PC)

  res://nx/*.gd              the port's scripts (menu, cursor, renderer workarounds)

usage: make_switch_pck.py "<...>/Buckshot Roulette.exe" out/buckshot_roulette.pck [--icon-nro <buckshot_roulette.nro>]
         --icon-nro: also put the game's own icon on that NRO (the release NRO has the default homebrew icon)
       make_switch_pck.py --manifest <dir> [version]   writes <dir>/manifest.json and <dir>/files/ for the website's
                                             in-browser builder (site/app.js), from the same lists as here
"""
import glob, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # pcklib.py sits next to this script (also when run with python -I)
from pcklib import read_pck, write_pck  # noqa: E402
import nro_icon  # noqa: E402
# repo layout: tools/ next to patch/; release layout: patch/ next to this script
PATCH = next(p for p in (os.path.join(HERE, "patch"), os.path.join(HERE, "..", "patch")) if os.path.isdir(p))
STUB = os.path.join(PATCH, "steam_stub", "SteamStub.gd")

OVERRIDE = b"""[autoload]

Steam="*res://nx/SteamStub.gd"
NxCursor="*res://nx/NxCursor.gd"
NxMenu="*res://nx/NxMenu.gd"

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
SCENE_CHANGE = b"get_tree().change_scene_to_file("
SCENE_CHANGE_NX = b"NxMenu.nx_change_scene("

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
    # The lobby's VHS filter subtracts pow(x, 3.0) with x slightly below zero for 1.5 s out of every 3 s. pow() of a
    # negative number is undefined in GLSL: PC drivers return the cube, the Switch's GPU returns NaN, which blacked out
    # the whole screen in that half of the cycle. The cube written out is the same value without the NaN.
    "res://multiplayer/misc/vhs_shader.gdshader": [
        (b"final.rgb = yiq2rgb(vec3(y, i, q)) - pow(s + e * 2.0, 3.0);",
         b"float k = s + e * 2.0; // Switch port: pow() of a negative number is NaN on the Switch (make_switch_pck.py)\n"
         b"    // Switch port: 1.5x brighter, the green lobby text was hard to read (OLED especially)\n"
         b"    final.rgb = (yiq2rgb(vec3(y, i, q)) - k * k * k) * 1.5;"),
    ],
    # The multiplayer ending's sky. Its clouds are value noise hashed with 32-bit integer overflow (FastNoiseLite); on the
    # Switch that came out as scattered blotches instead of clouds. The same value noise with a float hash (any GPU).
    # The moon's pow() of a possibly negative number is NaN on the Switch: written as a product.
    "res://multiplayer/misc/mp_shader_sky.gdshader": [
        (b"\tfloat val_coord( int seed, int x_primed, int y_primed )\n"
         b"\t{\n"
         b"\t    int hash = hash( seed, x_primed, y_primed );\n"
         b"\t    hash *= hash;\n"
         b"\t    hash ^= hash << 19;\n"
         b"\t    return float( hash ) * ( 1.0 / 2147483648.0 );\n"
         b"\t}\n",
         b"\t// Switch port: float hash instead of the integer one (make_switch_pck.py), value in [-1, 1)\n"
         b"\tfloat val_coord( int seed, float x_cell, float y_cell )\n"
         b"\t{\n"
         b"\t    vec3 p3 = fract( vec3( x_cell, y_cell, float( seed ) * 17.0 + 0.5 ) * vec3( 0.1031, 0.1030, 0.0973 ));\n"
         b"\t    p3 += dot( p3, p3.yzx + 33.33 );\n"
         b"\t    return fract(( p3.x + p3.y ) * p3.z ) * 2.0 - 1.0;\n"
         b"\t}\n"),
        (b"\t    int x1 = int( floor( x ));\n"
         b"\t    int y1 = int( floor( y ));\n"
         b"\n"
         b"\t    float xs = x - float( x1 );\n"
         b"\t    float ys = y - float( y1 );\n"
         b"\n"
         b"\t    x1 *= PRIME_X;\n"
         b"\t    y1 *= PRIME_Y;\n"
         b"\t    int x0 = x1 - PRIME_X;\n"
         b"\t    int y0 = y1 - PRIME_Y;\n"
         b"\t    int x2 = x1 + PRIME_X;\n"
         b"\t    int y2 = y1 + PRIME_Y;\n"
         b"\t    int x3 = x1 + ( PRIME_X << 1 );\n"
         b"\t    int y3 = y1 + ( PRIME_Y << 1 );\n",
         b"\t    float x1 = floor( x );\n"
         b"\t    float y1 = floor( y );\n"
         b"\n"
         b"\t    float xs = x - x1;\n"
         b"\t    float ys = y - y1;\n"
         b"\n"
         b"\t    float x0 = x1 - 1.0;\n"
         b"\t    float y0 = y1 - 1.0;\n"
         b"\t    float x2 = x1 + 1.0;\n"
         b"\t    float y2 = y1 + 1.0;\n"
         b"\t    float x3 = x1 + 2.0;\n"
         b"\t    float y3 = y1 + 2.0;\n"),
        (b"pow( radius, 2 );", b"radius * radius;"),
        (b"float h = pow( b, 2 ) - c;", b"float h = b * b - c;"),
    ],
}


CHECK = "res://scripts/MenuManager.gd"
EDITED_SCRIPTS = ("res://scripts/", "res://multiplayer/")  # every .gd under these gets SCENE_CHANGE -> SCENE_CHANGE_NX


def port_files():
    """{res:// path: bytes} of everything the port adds to the pack."""
    extra = {"res://nx/SteamStub.gd": open(STUB, "rb").read(),
             "res://nx/SteamNet.gd": open(os.path.join(os.path.dirname(STUB), "SteamNet.gd"), "rb").read()}
    for p in sorted(glob.glob(os.path.join(PATCH, "nx", "*.gd"))):
        extra["res://nx/" + os.path.basename(p)] = open(p, "rb").read()
    extra["res://override.cfg"] = OVERRIDE
    return extra


def write_manifest(out_dir, port_version=""):
    """The same lists for the website's builder: the port's files, the script edits and the game icon's path."""
    import json
    files_dir = os.path.join(out_dir, "files")
    os.makedirs(files_dir, exist_ok=True)
    extra = {}
    for path, data in port_files().items():
        name = path[len("res://"):].replace("/", "__")
        with open(os.path.join(files_dir, name), "wb") as f:
            f.write(data)
        extra[path] = "files/" + name
    with open(os.path.join(out_dir, "manifest.json"), "w") as f:
        json.dump({
            "check": CHECK,
            "extra": extra,
            "edits": {path: [[a.decode(), b.decode()] for a, b in pairs] for path, pairs in SCRIPT_EDITS.items()},
            "edit_all": {"prefixes": list(EDITED_SCRIPTS), "suffix": ".gd",
                         "pairs": [[SCENE_CHANGE.decode(), SCENE_CHANGE_NX.decode()]]},
            "icon": nro_icon.ICON_PATH,
            "port_version": port_version,
        }, f, indent=1)
    print("wrote %s (%d files)" % (os.path.join(out_dir, "manifest.json"), len(extra)))


def main():
    args = sys.argv[1:]
    if len(args) in (2, 3) and args[0] == "--manifest":
        write_manifest(args[1], args[2] if len(args) == 3 else "")
        return
    icon_nro = None
    if "--icon-nro" in args:
        i = args.index("--icon-nro")
        if i + 1 >= len(args):
            sys.exit(__doc__)
        icon_nro = args[i + 1]
        del args[i:i + 2]
    if len(args) != 2:
        sys.exit(__doc__)
    src, dst = args
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    extra = port_files()
    icon_png = None

    with open(src, "rb") as f:
        version, entries = read_pck(f)
        if not any(e.path == CHECK for e in entries):
            sys.exit("this does not look like Buckshot Roulette's game data")
        print("read %d files from %s" % (len(entries), src))
        for e in entries:
            if e.path == nro_icon.ICON_PATH:
                f.seek(e.offset)
                icon_png = f.read(e.size)
            if e.path not in SCRIPT_EDITS and (not e.path.endswith(".gd") or not e.path.startswith(EDITED_SCRIPTS)):
                continue
            f.seek(e.offset)
            code = f.read(e.size)
            new = code
            for a, b in SCRIPT_EDITS.get(e.path, []):
                if a not in new:
                    sys.exit("unexpected game version: %s has changed" % e.path)
                new = new.replace(a, b)
            # every scene change shows "Loading..." first (NxMenu.nx_change_scene)
            if e.path.endswith(".gd"):
                new = new.replace(SCENE_CHANGE, SCENE_CHANGE_NX)
            if new != code:
                extra[e.path] = new
        # every file with edits must be in the game (the website builder checks the same): a moved shader would
        # otherwise be packed without its fix
        found = {e.path for e in entries}
        missing = [p for p in SCRIPT_EDITS if p not in found]
        if missing:
            sys.exit("unexpected game version: missing " + ", ".join(missing))
        items = [(e.path, (f, e.offset, e.size, e.md5)) for e in entries if e.path not in extra]
        items += list(extra.items())
        count = write_pck(dst, version[1:], items)
    print("wrote %s (%d files)" % (dst, count))
    if icon_nro:
        if icon_png is None:
            print("note: the game's icon was not found; the NRO keeps its icon")
        else:
            nro_icon.set_icon(icon_nro, nro_icon.icon_jpeg(icon_png))
            print("put the game's icon on %s" % icon_nro)


if __name__ == "__main__":
    main()
