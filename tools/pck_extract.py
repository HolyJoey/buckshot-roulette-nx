#!/usr/bin/env python3
"""Extract a Godot 4.x PCK, standalone or embedded in an exported executable.

usage: pck_extract.py <game.exe|game.pck> <out_dir> [--list] [--raw-pck out.pck]
"""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pcklib import FILE_ENCRYPTED, copy_range, find_pck, read_pck  # noqa: E402


def main():
    a = sys.argv[1:]
    if len(a) < 2:
        sys.exit(__doc__)
    src, out = a[0], a[1]
    only_list = "--list" in a
    raw = a[a.index("--raw-pck") + 1] if "--raw-pck" in a else None
    with open(src, "rb") as f:
        start, size = find_pck(f)
        version, entries = read_pck(f)
        print("PCK v%d engine %d.%d.%d at %d size %d" % (*version, start, size))
        if raw:
            with open(raw, "wb") as o:
                copy_range(f, start, size, o)
            print("wrote raw pck", raw)
        enc = sum(1 for e in entries if e.flags & FILE_ENCRYPTED)
        for e in entries:
            if only_list:
                print("%10d %s%s" % (e.size, e.path, " [enc]" if e.flags & FILE_ENCRYPTED else ""))
                continue
            rel = e.path[6:] if e.path.startswith("res://") else e.path
            dst = os.path.join(out, *rel.split("/"))
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, "wb") as o:
                copy_range(f, e.offset, e.size, o)
        print("%d files, %d bytes, %d encrypted" % (len(entries), sum(e.size for e in entries), enc))


if __name__ == "__main__":
    main()
