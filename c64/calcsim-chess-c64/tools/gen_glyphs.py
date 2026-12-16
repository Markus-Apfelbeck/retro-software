#!/usr/bin/env python3
"""gen_glyphs: CalcSim Chess C64's own chess figurines, drawn from simple geometric shapes (circles, polygons, rectangles)
in the style of the diagrams of the FIDE Laws of Chess (style reference only; nothing copied): a white piece is an
outline with its inner lines, a black piece a solid shape with its inner lines cut out.

Outputs (ACME source):
  G24   6 types x 3 forms x 64 bytes, sprite format (24 x 21, 3 bytes per row): OUTLINE, SOLID, MASK
  G12   6 types x 2 forms x 24 bytes (12 x 12): rendered for the preview only, not assembled (the trays use G16)
  G8    6 types x 8 bytes (8 x 8): figurines for the move list
Type order: P N B R Q K (the engine's piece codes 1 2 5 6 7 3 map onto it in the shell).
usage: gen_glyphs.py OUT.a [PREVIEW.png]"""
import os, sys
from PIL import Image, ImageDraw

SS = 8  # supersampling


def shapes(t):
    """(filled primitives, inner lines) in a 24 x 21 box, units of pixels"""
    F, L = [], []
    base = lambda y0=17.2, y1=20.4, x0=4.6, x1=19.4: F.append(("rect", (x0, y0, x1, y1)))
    if t == "P":
        F.append(("circle", (12, 5.2, 3.4)))
        F.append(("ellipse", (12, 9.6, 4.2, 1.4)))
        F.append(("poly", [(10.2, 9.5), (13.8, 9.5), (15.6, 15.5), (17.5, 17.4), (6.5, 17.4), (8.4, 15.5)]))
        base(17.2, 20.4, 5.4, 18.6)
        L += [[(6.6, 17.2), (17.4, 17.2)], [(8.6, 10.6), (15.4, 10.6)]]
    elif t == "R":
        base()
        F.append(("poly", [(7.6, 8.4), (16.4, 8.4), (16.8, 17.2), (7.2, 17.2)]))
        F.append(("rect", (5.8, 5.0, 18.2, 8.6)))
        for x0, x1 in [(5.8, 8.6), (10.6, 13.4), (15.4, 18.2)]:
            F.append(("rect", (x0, 1.6, x1, 5.2)))
        L += [[(6.0, 8.4), (18.0, 8.4)], [(7.4, 15.0), (16.6, 15.0)], [(5.0, 17.2), (19.0, 17.2)]]
    elif t == "B":
        base(17.6, 20.4, 5.0, 19.0)
        F.append(("circle", (12, 2.2, 1.7)))
        F.append(("poly", [(12, 3.2), (15.6, 7.4), (16.4, 10.8), (15.0, 13.6), (9.0, 13.6), (7.6, 10.8), (8.4, 7.4)]))
        F.append(("poly", [(9.2, 13.4), (14.8, 13.4), (15.4, 15.6), (8.6, 15.6)]))
        F.append(("poly", [(8.8, 15.4), (15.2, 15.4), (17.2, 17.8), (6.8, 17.8)]))
        L += [[(13.4, 6.6), (11.0, 10.4)], [(12, 8.0), (12, 8.0)], [(8.8, 13.6), (15.2, 13.6)],
              [(8.6, 15.6), (15.4, 15.6)], [(5.2, 17.8), (18.8, 17.8)]]
    elif t == "N":
        base(17.4, 20.4, 5.0, 19.2)
        F.append(("poly", [(7.4, 17.6), (7.6, 15.2), (9.6, 12.8), (8.6, 11.8), (6.6, 12.6), (5.0, 12.4),
                           (3.8, 11.0), (4.2, 9.6), (7.4, 6.2), (8.4, 4.0), (9.4, 1.4), (10.6, 3.6),
                           (12.6, 3.4), (16.0, 5.0), (18.2, 8.6), (18.8, 12.6), (18.6, 17.6)]))
        L += [[(8.0, 7.8), (8.6, 7.6)], [(4.8, 11.0), (5.4, 11.0)], [(12.0, 4.6), (16.2, 8.8), (17.0, 13.0)],
              [(5.2, 17.4), (19.0, 17.4)]]
    elif t == "Q":
        base(17.6, 20.4, 5.0, 19.0)
        tips = [(3.4, 5.4), (7.4, 3.2), (12, 2.2), (16.6, 3.2), (20.6, 5.4)]
        for x, y in tips:
            F.append(("circle", (x, y, 1.5)))
        F.append(("poly", [(3.4, 5.4), (7.0, 10.2), (7.4, 3.2), (10.0, 9.6), (12, 2.2), (14.0, 9.6),
                           (16.6, 3.2), (17.0, 10.2), (20.6, 5.4), (18.0, 15.6), (6.0, 15.6)]))
        F.append(("ellipse", (12, 16.4, 6.4, 1.6)))
        L += [[(6.4, 14.4), (17.6, 14.4)], [(5.6, 17.6), (18.4, 17.6)]]
    elif t == "K":
        base(17.6, 20.4, 5.0, 19.0)
        F.append(("rect", (11.1, 0.4, 12.9, 6.0)))
        F.append(("rect", (9.4, 1.8, 14.6, 3.4)))
        F.append(("poly", [(12, 7.0), (13.6, 8.6), (12, 11.2), (10.4, 8.6)]))
        F.append(("ellipse", (8.0, 11.0, 4.0, 3.4)))
        F.append(("ellipse", (16.0, 11.0, 4.0, 3.4)))
        F.append(("poly", [(4.4, 11.6), (12, 10.6), (19.6, 11.6), (17.8, 16.0), (6.2, 16.0)]))
        F.append(("ellipse", (12, 16.6, 6.2, 1.4)))
        L += [[(12, 9.6), (12, 15.0)], [(6.4, 14.6), (17.6, 14.6)], [(5.4, 17.6), (18.6, 17.6)]]
    return F, L


def render(t, w, h, scale, dx=0.0, dy=0.0, line_w=1.0, bold=False):
    F, L = shapes(t)
    W, H = w * SS, h * SS
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    s = lambda x, y: ((x * scale + dx) * SS, (y * scale + dy) * SS)
    for kind, a in F:
        if kind == "rect":
            x0, y0, x1, y1 = a
            d.rectangle([s(x0, y0), s(x1, y1)], fill=255)
        elif kind == "circle":
            x, y, r = a
            (cx, cy), rr = s(x, y), r * scale * SS
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=255)
        elif kind == "ellipse":
            x, y, rx, ry = a
            (cx, cy) = s(x, y)
            d.ellipse([cx - rx * scale * SS, cy - ry * scale * SS, cx + rx * scale * SS, cy + ry * scale * SS], fill=255)
        elif kind == "poly":
            d.polygon([s(x, y) for x, y in a], fill=255)
    mask = [[0] * w for _ in range(h)]
    px = img.load()
    for y in range(h):
        for x in range(w):
            tot = sum(px[x * SS + i, y * SS + j] for i in range(SS) for j in range(SS))
            mask[y][x] = 1 if tot >= 255 * SS * SS * 0.45 else 0
    lines = Image.new("L", (W, H), 0)
    dl = ImageDraw.Draw(lines)
    for pl in L:
        pts = [s(x, y) for x, y in pl]
        if len(pts) == 2 and pts[0] == pts[1]:
            x, y = pts[0]
            dl.ellipse([x - SS * 0.6, y - SS * 0.6, x + SS * 0.6, y + SS * 0.6], fill=255)
        else:
            dl.line(pts, fill=255, width=max(1, int(SS * line_w)))
    lp = lines.load()
    det = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            tot = sum(lp[x * SS + i, y * SS + j] for i in range(SS) for j in range(SS))
            det[y][x] = 1 if mask[y][x] and tot >= 255 * SS * SS * 0.3 else 0
    def inside(x, y):
        return 0 <= x < w and 0 <= y < h and mask[y][x]
    edge = [[1 if mask[y][x] and not all(inside(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) else 0
             for x in range(w)] for y in range(h)]
    if bold:
        # (LEO II, bold set) a 2-pixel outline: the edge plus the mask pixels 4-adjacent to it, and the inner lines
        # widened by one pixel to the right; the MASK stays the same, so the white fill sprites still fit
        def at(a, x, y):
            return 0 <= x < w and 0 <= y < h and a[y][x]
        edge = [[1 if mask[y][x] and (edge[y][x] or any(at(edge, x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))))
                 else 0 for x in range(w)] for y in range(h)]
        det = [[1 if mask[y][x] and (det[y][x] or at(det, x - 1, y)) else 0 for x in range(w)] for y in range(h)]
    outline = [[edge[y][x] | det[y][x] for x in range(w)] for y in range(h)]
    solid = [[mask[y][x] & (1 - det[y][x]) for x in range(w)] for y in range(h)]
    return outline, solid, mask


def rows_bytes(bm, nbytes):
    out = []
    for r in bm:
        v = 0
        for x, b in enumerate(r):
            v |= b << (8 * nbytes - 1 - x)
        out += list(v.to_bytes(nbytes, "big"))
    return out


TYPES = "PNBRQK"
OUTLINE_THIN = True  # the bold set's OUTLINE form: 1 pixel (see main)
FIG16 = {   # drawn by hand where the 16-px rendering loses the shape; others rendered at 0.68
    "P": ["................", "................", "................", "......####......", ".....######.....",
          ".....######.....", "......####......", ".....######.....", "......####......", "......####......",
          ".....######.....", "....########....", "...##########...", "..############..", "..############..",
          "................"],
    "B": ["................", ".......##.......", "......####......", ".......##.......", "......####......",
          ".....##.###.....", "....###.####....", "....##.#####....", ".....######.....", "......####......",
          ".....######.....", "....########....", "..############..", "..############..", "................",
          "................"],
}
FIG12 = {
    "P": ["............", ".....##.....", "....####....", "....####....", ".....##.....", "....####....",
          ".....##.....", "....####....", "...######...", "..########..", "..########..", "............"],
    "N": ["............", "....#.#.....", "...######...", "..########..", ".####.####..", ".##..#####..",
          ".....#####..", "....######..", "...#######..", "..########..", "..########..", "............"],
    "B": ["............", ".....##.....", "....####....", "...###.##...", "...##.###...", "...######...",
          "....####....", ".....##.....", "....####....", "..########..", "..########..", "............"],
    "R": ["............", "..##.##.##..", "..########..", "..########..", "...######...", "...######...",
          "...######...", "...######...", "..########..", "..########..", "..########..", "............"],
    "Q": ["............", "#...#..#...#", "##..#..#..##", ".##.####.##.", ".##########.", "..########..",
          "...######...", "...######...", "..########..", "..########..", "..########..", "............"],
    "K": [".....##.....", "....####....", ".....##.....", "..##.##.##..", ".##########.", ".##########.",
          "..########..", "...######...", "..########..", "..########..", "..########..", "............"],
}
FIG8 = {
    "P": ["........", "...#....", "..###...", "...#....", "..###...", ".#####..", ".#####..", "........"],
    "N": ["..#.#...", ".#####..", "#######.", "##.####.", "...####.", "..#####.", ".######.", "........"],
    "B": ["...#....", "..###...", ".##.##..", ".#####..", "..###...", ".#####..", "#######.", "........"],
    "R": ["#.#.#.#.", "#######.", ".#####..", "..###...", "..###...", ".#####..", "#######.", "........"],
    "Q": ["#..#..#.", "#.###.#.", "#######.", ".#####..", "..###...", ".#####..", "#######.", "........"],
    "K": ["...#....", "..###...", "...#....", ".#####..", "#######.", ".#####..", ".#####..", "........"],
}


def main():
    bold = "--bold" in sys.argv
    if bold:
        sys.argv.remove("--bold")
    out = sys.argv[1]
    o = ["; generated by tools/gen_glyphs.py: CalcSim Chess C64's own figurines (FIDE-diagram style), type order P N B R Q K"]
    g24, g12, g8, g16 = {}, {}, {}, {}
    # G24 goes to its own file (glyph24.a next to OUT): the exhibit assembles it at its run address, the sprite
    # blocks at $C400, and keeps it out of the code area (docs/DESIGN.md, the memory map)
    o24 = ["; generated by tools/gen_glyphs.py: CalcSim Chess C64's own figurines, the sprite forms (assembled at $C400)",
           "G24\t; 6 types x (OUTLINE, SOLID, MASK), 64 bytes each (sprite blocks)"]
    for t in TYPES:
        f = render(t, 24, 21, 1.0, bold=bold)
        if bold and OUTLINE_THIN:
            # (LEO II, a project decision on scheme B) the OUTLINE form stays 1 pixel: on the yellow squares a white
            # piece is this outline over a white fill sprite, and a 2-pixel outline left the pawn and the bishop
            # mostly black (read as black pieces on NTSC). SOLID (black pieces, and the white silhouettes on the
            # dark squares) keeps the bold inner lines.
            f = (render(t, 24, 21, 1.0)[0], f[1], f[2])
        g24[t] = f
        for form in f:
            b = rows_bytes(form, 3) + [0]
            o24.append("\t!byte " + ",".join(f"${x:02x}" for x in b))
    o.append("G16\t; 6 types x (OUTLINE, SOLID), 16 rows x 2 bytes: the trays")
    for t in TYPES:
        if t in FIG16:
            ma = [[1 if c == "#" else 0 for c in r] for r in FIG16[t]]
            ins = lambda x, y: 0 <= x < 16 and 0 <= y < 16 and ma[y][x]
            ol = [[1 if ma[y][x] and not all(ins(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) else 0
                   for x in range(16)] for y in range(16)]
            f = (ol, ma, ma)
        else:
            f = render(t, 16, 16, 0.68, -0.2, 0.6, 0.7)
        g16[t] = f
        for form in f[:2]:
            o.append("\t!byte " + ",".join(f"${x:02x}" for x in rows_bytes(form, 2)))
    # G12 (12 x 12 tray figurines) is no longer assembled: the trays use G16 since the 16 x 16 trays;
    # it is still rendered for the preview image
    for t in TYPES:
        ma = [[1 if c == "#" else 0 for c in r] for r in FIG12[t]]
        ins = lambda x, y: 0 <= x < 12 and 0 <= y < 12 and ma[y][x]
        ol = [[1 if ma[y][x] and not all(ins(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) else 0
               for x in range(12)] for y in range(12)]
        f = (ol, ma, ma)
        g12[t] = f
    # G8 goes to its own file (glyph8.a next to OUT): the exhibit runs G16 and G8 in two separate pieces of RAM
    # outside the code area (LEO I; docs/DESIGN.md, the memory map)
    o8 = ["; generated by tools/gen_glyphs.py: CalcSim Chess C64's own figurines, the move-list forms",
          "G8\t; 6 types x 8 rows: move-list figurines (drawn by hand: at 8 pixels shapes need it)"]
    for t in TYPES:
        bm = [[1 if c == "#" else 0 for c in r] for r in FIG8[t]]
        g8[t] = (bm, bm)
        o8.append("\t!byte " + ",".join(f"${x:02x}" for x in rows_bytes(bm, 1)))
    if bold:
        # (LEO II) the bold set changes only the board's sprite forms: G24B in glyph24b.a, selected by BOLD = 1
        o24[0] += " (bold set: 2-pixel outlines, gen_glyphs.py --bold)"
        open(os.path.join(os.path.dirname(out), "glyph24b.a"), "w").write("\n".join(o24) + "\n")
    else:
        open(out, "w").write("\n".join(o) + "\n")
        open(os.path.join(os.path.dirname(out), "glyph24.a"), "w").write("\n".join(o24) + "\n")
        open(os.path.join(os.path.dirname(out), "glyph8.a"), "w").write("\n".join(o8) + "\n")
    if len(sys.argv) > 2:
        Z = 4
        img = Image.new("RGB", (24 * 13 * Z, 24 * 4 * Z), (255, 255, 255))
        px = img.load()
        LIGHT, DARK, INK, PAPER = (255, 255, 255), (138, 138, 138), (0, 0, 0), (255, 255, 255)
        def put(bm, ox, oy, colour, z=Z):
            for y, r in enumerate(bm):
                for x, b in enumerate(r):
                    if b:
                        for i in range(z):
                            for j in range(z):
                                px[(ox + x) * z + i, (oy + y) * z + j] = colour
        def sq(ox, oy, c):
            for y in range(24):
                for x in range(24):
                    for i in range(Z):
                        for j in range(Z):
                            px[(ox + x) * Z + i, (oy + y) * Z + j] = c
        for i, t in enumerate(TYPES):
            ol, so, ma = g24[t]
            for row, (light, white) in enumerate([(1, 1), (0, 1), (1, 0), (0, 0)]):
                ox, oy = 24 * i, 24 * row
                sq(ox, oy, LIGHT if light else DARK)
                if white:
                    put(ol if light else so, ox, oy + 2, INK if light else PAPER)
                else:
                    put(so, ox, oy + 2, INK)
            # sprites over a dark square: mask in white, outline in black (white piece); mask white + solid black
            ox = 24 * (6 + i)
            sq(ox, 0, DARK)
            put(ma, ox, 2, PAPER); put(ol, ox, 2, INK)
            sq(ox, 24, DARK)
            put(ma, ox, 26, PAPER); put(so, ox, 26, INK)
            ol12, so12, _ = g12[t]
            put(ol12, ox, 50, INK); put(so12, ox + 12, 50, INK)
            put(g8[t][0], ox, 64, INK); put(g8[t][1], ox + 10, 64, INK)
        img.save(sys.argv[2])
        s = Image.new("RGB", (16 * 13, 20), (255, 255, 255))
        sp = s.load()
        for i, t in enumerate(TYPES):
            ol, so, _ = g16[t]
            for y in range(16):
                for x in range(16):
                    if ol[y][x]:
                        sp[i * 16 + x, 2 + y] = (0, 0, 0)
                    if so[y][x]:
                        sp[(6 + i) * 16 + 8 + x, 2 + y] = (0, 0, 0)
        base = sys.argv[2].rsplit(".", 1)[0]
        s.save(base + "-g16-x1.png")
        s.resize((s.width * 2, s.height * 2), 0).save(base + "-g16-x2.png")
        s.resize((s.width * 5, s.height * 5), 0).save(base + "-g16-x5.png")


if __name__ == '__main__':
    main()
