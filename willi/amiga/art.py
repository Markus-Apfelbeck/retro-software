#!/usr/bin/env python3
"""art: willi/front's men, text face and icons as the Amiga's bit planes: writes art.h beside this file.

  python3 amiga/art.py

The men come in two heights for 28 points of width: 28 rows for PAL's points, which are nearly square, and 22 for NTSC's, which are
taller than wide. Each row is a mask and four planes, the leftmost point the highest bit. Our own code, MIT licence.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "front"))
import fontread  # noqa: E402
import pieces  # noqa: E402

LINE, WHITE, BONE, BONE2, BONE3, EBONY, EBONY2, EBONY3 = 3, 4, 5, 6, 7, 8, 9, 10      # gfx.h
INKS = [[LINE, BONE3, BONE2, BONE, WHITE], [LINE, EBONY3, EBONY3, EBONY2, EBONY]]     # by tone, for each colour


def man(name, black, rows):
    out = []
    for r in pieces.render(name, 28, rows):
        ink = [None if t is None else INKS[black][t] for t in r]
        words = [sum((v is not None) << (31 - x) for x, v in enumerate(ink))]
        words += [sum((v is not None and v >> p & 1) << (31 - x) for x, v in enumerate(ink)) for p in range(4)]
        out.append("{ 0x%08xul, { 0x%08xul, 0x%08xul, 0x%08xul, 0x%08xul } }" % tuple(words))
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
         "typedef struct { unsigned long mask, plane[4]; } art_row;",
         "typedef struct { unsigned char width; unsigned short rows[9]; } art_glyph;"]
    for rows in (28, 22):
        o.append("static const art_row art_men%d[2][6][%d] = {" % (rows, rows))
        for black in range(2):
            o.append("  {")
            for name in pieces.ORDER:
                o.append("    {  /* %s, %s */" % (name, "Black" if black else "White"))
                o += ["      " + r + "," for r in man(name, black, rows)]
                o.append("    },")
            o.append("  },")
        o.append("};")
    font = fontread.load()
    last = max(map(ord, font))
    o.append("#define ART_GLYPHS %d" % (last - 31))
    o.append("static const art_glyph art_font[ART_GLYPHS] = {  /* from the blank on; width 0: no such character */")
    for i in range(32, last + 1):
        w, r = font.get(chr(i), (0, [0] * 9))
        o.append("  { %d, { %s } },%s" % (w, ", ".join("0x%04x" % (v << (16 - w)) for v in r), "  /* %s */" % chr(i) if i > 32 and w else ""))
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
