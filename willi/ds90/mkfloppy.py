#!/usr/bin/env python3
"""mkfloppy.py: a raw 720 KB floppy (80 x 2 x 9 x 512 bytes) for the DIAB DS90, a V7 tar that D-NIX reads with `tar -xvf /dev/mf0`.

usage: python3 -I mkfloppy.py OUT.img source DIR        Willi's sources and ds90/build.sh in one directory DIR
       python3 -I mkfloppy.py OUT.img NAME=PATH ...     the given files (NAME ending in /: a directory; a file that is
                                                        executable here goes in with mode 755, any other with 644)
"""
import glob
import os
import sys

WILLI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE = 80 * 2 * 9 * 512


def header(name, size, mode, kind):
    h = bytearray(512)
    h[:len(name)] = name.encode()
    h[100:108] = b"%06o \0" % mode
    h[108:116] = h[116:124] = b"000000 \0"
    h[124:136] = b"%011o " % size
    h[136:148] = b"%011o " % 531187200           # 1 November 1986: the same bytes at every build
    h[156] = ord(kind)
    h[148:156] = b"        "
    h[148:156] = b"%06o\0 " % sum(h)
    return bytes(h)


def source(top):
    """The flat directory the 1989 compiler builds in: D-NIX 5.3 has no make of the Makefile's kind."""
    files = []
    for pattern in ("c/*.c", "c/*.h", "uci/*.c", "uci/*.h", "m68k/68000/*.s", "ds90/*.c", "ds90/*.h", "ds90/build.sh"):
        files += [(os.path.basename(f), f) for f in sorted(glob.glob(os.path.join(WILLI, pattern)))]
    names = [n for n, _ in files]
    twice = {n for n in names if names.count(n) > 1}
    if twice:
        sys.exit("two sources of one name: " + " ".join(sorted(twice)))
    yield top + "/", None
    for d in ("inc", "inc/sys", "m68k"):
        yield f"{top}/{d}/", None
    for n, f in files:
        yield f"{top}/{n}", f
    for d, pattern in (("inc", "ds90/inc/*.h"), ("inc/sys", "ds90/inc/sys/*.h"), ("m68k", "m68k/layout.h")):
        for f in sorted(glob.glob(os.path.join(WILLI, pattern))):
            yield f"{top}/{d}/{os.path.basename(f)}", f


def main():
    out, args = sys.argv[1], sys.argv[2:]
    members = source(args[1]) if args[0] == "source" else (m.split("=", 1) for m in args)
    img = bytearray()
    for name, path in members:
        if name.endswith("/"):
            img += header(name, 0, 0o755, "5")
            continue
        with open(path, "rb") as f:
            data = f.read()
        img += header(name, len(data), 0o755 if os.access(path, os.X_OK) else 0o644, "0") + data
        img += bytes(-len(img) % 512)
    img += bytes(1024)
    if len(img) > SIZE:
        sys.exit(f"too big for one floppy: {len(img)} bytes")
    with open(out, "wb") as f:
        f.write(img + bytes(SIZE - len(img)))
    print(f"{out}: {len(img)} of {SIZE} bytes")


if __name__ == "__main__":
    main()
