#!/usr/bin/env python3
"""art: willi/front's men, text face and icons as the Amiga's bit planes: writes art.h beside this file.

  python3 amiga/art.py

The men come in two heights for 28 points of width: 28 rows for PAL's points, which are nearly square, and 22 for NTSC's, which are
taller than wide. A man is kept once for both colours: each row is the three low planes of White's inks, the leftmost point
the highest bit. Every ink of White's has one of those bits, so the planes together are the mask; gfx_man() makes Black's inks of them. Our own code, MIT licence.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "front"))
import fontread  # noqa: E402
import pieces  # noqa: E402

LINE, WHITE, BONE, BONE2, BONE3 = 3, 4, 5, 6, 7      # gfx.h
INKS = [LINE, BONE3, BONE2, BONE, WHITE]                # by tone


def man(name, rows):
    out = []
    for r in pieces.render(name, 28, rows):
        ink = [None if t is None else INKS[t] for t in r]
        words = [sum((v is not None and v >> p & 1) << (31 - x) for x, v in enumerate(ink)) for p in range(3)]
        out.append("{ { 0x%08xul, 0x%08xul, 0x%08xul } }" % tuple(words))
    return out


def icons():
    art, cur = {}, None
    for line in open(os.path.join(os.path.dirname(fontread.__file__), "icons.txt")):
        if line.startswith("= "):
            cur = art.setdefault(line.split()[1], [])
        elif cur is not None and line.strip():
            cur.append(line.strip())
    return art


def bits(row, char):
    return sum((c == char) << (15 - x) for x, c in enumerate(row))


def main():
    o = ["/* art.h -- the men, the text face and the icons as bit planes; written by art.py from willi/front. Own drawings, MIT. */",
         "typedef struct { unsigned long plane[3]; } art_row;",
         "typedef struct { unsigned char width; unsigned char rows[9]; } art_glyph;"]
    for rows in (28, 22):
        o.append("static const art_row art_men%d[6][%d] = {" % (rows, rows))
        for name in pieces.ORDER:
            o.append("  {  /* %s */" % name)
            o += ["    " + r + "," for r in man(name, rows)]
            o.append("  },")
        o.append("};")
    font = fontread.load()
    last = max(map(ord, font))
    o.append("#define ART_GLYPHS %d" % (last - 31))
    o.append("static const art_glyph art_font[ART_GLYPHS] = {  /* from the blank on; width 0: no such character */")
    for i in range(32, last + 1):
        w, r = font.get(chr(i), (0, [0] * 9))
        o.append("  { %d, { %s } },%s" % (w, ", ".join("0x%02x" % (v << (8 - w)) for v in r), "  /* %s */" % chr(i) if i > 32 and w else ""))
    o.append("};")
    art = icons()
    o.append("static const unsigned short art_icons[5][2][8] = {  /* body, edge */")
    for name in pieces.ORDER[:5]:
        o.append("  { { %s }, { %s } },  /* %s */" % tuple([", ".join("0x%04x" % bits(r, c) for r in art[name][:8]) for c in "o#"] + [name]))
    o.append("};")
    with open(os.path.join(HERE, "art.h"), "w") as f:
        f.write("\n".join(o) + "\n")


if __name__ == "__main__":
    main()
