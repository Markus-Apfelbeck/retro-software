#!/usr/bin/env python3
"""pieces: CalcSim Chess C128's 80-column piece set. Each piece is drawn once as a silhouette in a 100 x 100 "visual" box
(square units, as the eye sees the screen), then sampled onto the VDC's cells, whose pixels are about 2.4 times as tall
as wide (640 x 200 on a 4:3 picture). Black pieces are the silhouettes; white pieces the outlines of the same
silhouettes (the silhouette less its erosion: two pixels across vertical edges, one row across horizontal ones, so the
line looks equally thick both ways). One pair of shapes per piece keeps the two sides the same size and stance.
usage: pieces.py COLS ROWS OUT.bin OUT.png
  COLS x ROWS: a square's cells (5 x 2: 40 x 16 pixels, the measured layout; 7 x 3: 56 x 24, the alternative)
  OUT.bin: per piece (P N B R Q K) and side (white outline, black silhouette) COLS*ROWS*8 bytes, cell by cell, row-major
  OUT.png: a preview of the 12 glyphs on light and dark squares at 2.4:1 pixel aspect"""
import sys
from PIL import Image, ImageDraw
S = 400                                     # the drawing's resolution: 4 per visual unit

def shape(kind):
    im = Image.new('1', (S, S), 0); d = ImageDraw.Draw(im)
    u = lambda *p: [v * 4 for v in p]
    def base(w=62, top=84, h=10):
        d.rounded_rectangle(u(50 - w / 2, top, 50 + w / 2, top + h), radius=8, fill=1)
    if kind == 'P':
        base(52, 84, 10)
        d.polygon(u(36, 84, 64, 84, 57, 52, 43, 52), fill=1)
        d.ellipse(u(38, 46, 62, 56), fill=1)
        d.ellipse(u(37, 20, 63, 48), fill=1)
    elif kind == 'R':
        base(64, 84, 10)
        d.polygon(u(28, 84, 72, 84, 66, 36, 34, 36), fill=1)
        d.rectangle(u(27, 26, 73, 38), fill=1)
        for x in (27, 44, 61):
            d.rectangle(u(x, 12, x + 12, 28), fill=1)
    elif kind == 'N':
        base(62, 84, 10)
        d.polygon(u(28, 84, 72, 84, 74, 60, 70, 40, 60, 22, 52, 14, 46, 20, 36, 22, 22, 40, 18, 52, 24, 58, 38, 50,
                    44, 52, 30, 70, 28, 84), fill=1)
        d.polygon(u(46, 20, 50, 6, 56, 18), fill=1)                     # the ear
    elif kind == 'B':
        base(58, 84, 10)
        d.polygon(u(36, 84, 64, 84, 58, 64, 42, 64), fill=1)
        d.ellipse(u(32, 22, 68, 70), fill=1)
        d.ellipse(u(44, 6, 56, 20), fill=1)
        d.polygon(u(50, 32, 70, 36, 70, 44, 50, 44), fill=0)            # the mitre's slit
    elif kind == 'Q':
        base(66, 84, 10)
        d.polygon(u(26, 84, 74, 84, 66, 56, 34, 56), fill=1)
        d.polygon(u(30, 58, 70, 58, 80, 20, 64, 40, 50, 14, 36, 40, 20, 20), fill=1)
        for x, y in ((20, 18), (50, 12), (80, 18), (35, 26), (65, 26)):
            d.ellipse(u(x - 5, y - 5, x + 5, y + 5), fill=1)
    elif kind == 'K':
        base(66, 84, 10)
        d.polygon(u(26, 84, 74, 84, 66, 50, 34, 50), fill=1)
        d.ellipse(u(24, 30, 76, 62), fill=1)
        d.rectangle(u(46, 4, 54, 32), fill=1)                           # the cross
        d.rectangle(u(38, 12, 62, 20), fill=1)
    return im

def sample(im, w, h):
    """w x h pixels over the 100 x 100 box; a pixel is set when at least half its area is covered."""
    px = im.load(); g = []
    for r in range(h):
        y0, y1 = r * S // h, (r + 1) * S // h
        row = []
        for c in range(w):
            x0, x1 = c * S // w, (c + 1) * S // w
            n = sum(px[x, y] for y in range(y0, y1, 2) for x in range(x0, x1, 2))
            tot = len(range(y0, y1, 2)) * len(range(x0, x1, 2))
            row.append(1 if 2 * n >= tot else 0)
        g.append(row)
    return g

def outline(g):
    h, w = len(g), len(g[0]); at = lambda r, c: g[r][c] if 0 <= r < h and 0 <= c < w else 0
    return [[1 if g[r][c] and not all(at(r + dr, c + dc) for dr in (-1, 0, 1) for dc in (-2, -1, 0, 1, 2)) else 0
             for c in range(w)] for r in range(h)]

def main():
    cols, rows, ob, op = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], sys.argv[4]
    w, h = cols * 8, rows * 8
    # a margin: the piece's box is the square less a column of pixels at each side and a row at the top
    glyphs = []
    for k in 'PNBRQK':
        g = sample(shape(k), w - 4, h - 1)
        g = [[0] * (w)] + [[0, 0] + row + [0, 0] for row in g]
        glyphs += [outline(g), g]
    out = bytearray()
    for g in glyphs:
        for cr in range(rows):
            for cc in range(cols):
                for y in range(8):
                    out.append(sum(g[cr * 8 + y][cc * 8 + x] << (7 - x) for x in range(8)))
    open(ob, 'wb').write(out)
    # the preview: two rows of six squares (white then black pieces), light and dark squares alternating; the dark
    # square is the reversed cell (the piece shows the background colour there), as on the VDC
    sx, sy = 2, 5                                   # 2 x 4.8 screen pixels per VDC pixel ~ 2.4:1
    fg, bg = (230, 230, 230), (40, 40, 140)
    im = Image.new('RGB', (6 * w * sx, 2 * h * sy), bg); px = im.load()
    for i, g in enumerate(glyphs):
        side, kind = i % 2, i // 2
        ox, oy = kind * w, side * h
        dark = (kind + side) % 2 == 1
        for r in range(h):
            for c in range(w):
                on = g[r][c] ^ dark
                for yy in range(sy):
                    for xx in range(sx):
                        px[(ox + c) * sx + xx, (oy + r) * sy + yy] = fg if on else bg
    im.save(op)
    print(f"{len(glyphs)} glyphs of {cols} x {rows} cells, {len(out)} bytes")

main()
