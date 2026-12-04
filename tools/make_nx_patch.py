"""Build out/nx_patch.pck: just the port's scripts (patch/nx/*.gd and patch/steam_stub/*.gd, as res://nx/*.gd).
The Switch engine loads sdmc:/switch/buckshot_roulette/nx_patch.pck after the main pack and lets it replace files,
so script changes need only this small upload. Project settings (override.cfg, autoload list) still come from the main pack.
usage: make_nx_patch.py [out/nx_patch.pck]"""
import glob, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pcklib import write_pck  # noqa: E402


def main():
    dst = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "out", "nx_patch.pck")
    # the multiplayer stand-in (SteamStub.gd, SteamNet.gd) lives in res://nx/ as well: the menu calls into it
    items = [("res://nx/" + os.path.basename(p), open(p, "rb").read())
             for d in ("nx", "steam_stub") for p in sorted(glob.glob(os.path.join(HERE, "..", "patch", d, "*.gd")))]
    write_pck(dst, (4, 1, 1), items)
    print("wrote %s (%s)" % (dst, ", ".join(p for p, _ in items)))


if __name__ == "__main__":
    main()
