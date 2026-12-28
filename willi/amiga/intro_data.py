#!/usr/bin/env python3
"""intro_data: the title picture (willi/front/title.py) and the tune's three waves for the intro: writes intro.raw and intro_data.h.

intro.raw becomes a hunk of chip memory (tools/elf2hunk.py --chip): the waves with a word of silence, then the packed picture, one
plane after the other. A plane's row is taken against the row four above it (the picture's dots repeat after four rows); the bytes
follow in runs: 1 to 127, that many bytes; 129 to 255, that many less 128 bytes of zero; 0 ends the plane, zeros fill its room. Our own code, MIT licence.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "front"))
import sound_data  # noqa: E402
import sounds  # noqa: E402
import title  # noqa: E402


def packed(rows):
    b = b"".join(bytes(x ^ y for x, y in zip(r, rows[i - 4] if i > 3 else bytes(40))) for i, r in enumerate(rows))
    out, i = bytearray(), 0
    while i < len(b):
        j = i
        while j < len(b) and b[j] == 0 and j - i < 127:
            j += 1
        if j > i:
            out.append(128 + j - i)
        else:
            while j < len(b) and j - i < 127 and (b[j] or b[j + 1:j + 2] != b"\0"):
                j += 1
            out.append(j - i)
            out += b[i:j]
        i = j
    return bytes(out) + b"\0"


ROOM = (5632, 4544, 2688, 2112)      # bytes for each packed plane, a little more than it takes: another name on the picture moves nothing


def main():
    raw = bytes(sound_data.byte(v) & 255 for name in ("bass", "lead", "chord") for v in sounds.wave(name)) + b"\0\0"
    waves, at, p = len(raw), [], title.picture()
    for plane in range(4):
        at.append(len(raw))
        plane_bytes = packed([bytes(sum((r[x + i] >> plane & 1) << (7 - i) for i in range(8)) for x in range(0, title.W, 8)) for r in p])
        if len(plane_bytes) > ROOM[plane]:
            sys.exit("intro_data: plane %d takes %d bytes, more than its room (ROOM)" % (plane, len(plane_bytes)))
        raw += plane_bytes.ljust(ROOM[plane], b"\0")
    with open(os.path.join(HERE, "intro.raw"), "wb") as f:
        f.write(raw)
    with open(os.path.join(HERE, "intro_data.h"), "w") as f:
        f.write("/* intro_data.h -- written by intro_data.py from willi/front/title.py. Our own picture, MIT licence. */\n")
        f.write("#define WAVES_BYTES %d\n#define RAW_BYTES %d\n" % (waves, len(raw)))
        f.write("static const unsigned short picture_at[4] = { %s };\n" % ", ".join(map(str, at)))
        f.write("static const unsigned short colours[16] = { %s };\n" % ", ".join("0x%03x" % c for c in title.COLOURS))
        f.write("static const unsigned char groups[16] = { %s };        /* the order in which they come out of the dark */\n" % ", ".join(map(str, title.GROUPS)))
        f.write("enum { BAR_X = %d, BAR_Y = %d, BAR_W = %d, BAR_H = %d };\n" % title.BAR)
    print("intro_data: %d bytes" % len(raw))


if __name__ == "__main__":
    main()
