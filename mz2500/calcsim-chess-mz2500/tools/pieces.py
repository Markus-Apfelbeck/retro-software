#!/usr/bin/env python3
"""pieces: the CHESS MSX2 edition's board pieces (clean-room design for this project, 10 Dec 2026).

Each piece is drawn from simple shapes (circles, ellipses, polygons) in a 20 x 20 unit box with square units, on a
large canvas, outlined by erosion, and reduced to the board's 40 x 20 pixels (SCREEN 7 pixels are half as wide as
tall, so one unit is 2 x 1 pixels). The bold outline of CHESS64 LEO II is kept: 1 physical pixel (2 x 1 screen
pixels) of black round every piece, light inner lines on the black pieces.

Each shape is stored once with 2 bits per pixel: 0 transparent, 1 outline, 2 fill, 3 inner line. The program
colours it twice when it builds the atlas in VRAM: white pieces 1 black, 2 white, 3 black; black pieces 1 black,
2 black, 3 grey on the fill (DESIGN-UI.md 4)."""
from PIL import Image, ImageDraw, ImageFilter

S = 24                      # canvas units per unit (isotropic)
N = 20                      # the unit box
OUT_W, OUT_H = 40, 20

def _canvas():
    return Image.new('L', (N * S, N * S), 0)

def _p(pts):
    return [(x * S, y * S) for x, y in pts]

def _ell(d, cx, cy, rx, ry, fill=255):
    d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=fill)

def _rect(d, x0, y0, x1, y1, fill=255):
    d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill)

def base(d):
    """the common pedestal: a wide foot with a step"""
    d.rounded_rectangle([3.5 * S, 16.6 * S, 16.5 * S, 19.2 * S], radius=0.8 * S, fill=255)
    d.polygon(_p([(5.0, 16.8), (6.2, 14.6), (13.8, 14.6), (15.0, 16.8)]), fill=255)

def shape(kind):
    """the silhouette mask and the inner-line mask of a piece on the canvas"""
    m, l = _canvas(), _canvas()
    d, dl = ImageDraw.Draw(m), ImageDraw.Draw(l)
    if kind == 'P':
        _ell(d, 10, 5.4, 3.1, 3.1)
        _ell(d, 10, 9.6, 3.9, 1.2)
        d.polygon(_p([(7.6, 9.6), (12.4, 9.6), (14.6, 16.0), (5.4, 16.0)]), fill=255)
        base(d)
        dl.line(_p([(6.4, 9.6), (13.6, 9.6)]), fill=255, width=int(0.9 * S))
    elif kind == 'R':
        d.polygon(_p([(4.6, 2.2), (7.0, 2.2), (7.0, 4.0), (8.8, 4.0), (8.8, 2.2), (11.2, 2.2), (11.2, 4.0),
                      (13.0, 4.0), (13.0, 2.2), (15.4, 2.2), (15.4, 6.6), (4.6, 6.6)]), fill=255)
        d.polygon(_p([(6.0, 6.4), (14.0, 6.4), (14.4, 15.0), (5.6, 15.0)]), fill=255)
        base(d)
        dl.line(_p([(5.4, 6.6), (14.6, 6.6)]), fill=255, width=int(0.9 * S))
        dl.line(_p([(5.6, 14.8), (14.4, 14.8)]), fill=255, width=int(0.9 * S))
    elif kind == 'B':
        _ell(d, 10, 1.9, 1.4, 1.4)
        d.polygon(_p([(10, 2.6), (13.6, 6.8), (13.4, 9.6), (11.6, 11.4), (8.4, 11.4), (6.6, 9.6), (6.4, 6.8)]),
                  fill=255)
        _ell(d, 10, 12.0, 4.2, 1.2)
        d.polygon(_p([(8.4, 12.0), (11.6, 12.0), (13.6, 15.6), (6.4, 15.6)]), fill=255)
        base(d)
        dl.line(_p([(11.4, 5.2), (9.4, 8.4)]), fill=255, width=int(0.9 * S))
        dl.line(_p([(6.2, 12.0), (13.8, 12.0)]), fill=255, width=int(0.9 * S))
    elif kind == 'N':
        d.polygon(_p([(5.6, 16.0), (6.2, 12.6), (8.4, 10.2), (7.0, 10.4), (4.6, 11.8), (3.0, 10.8), (3.0, 9.0),
                      (7.4, 4.6), (8.0, 2.2), (9.6, 3.6), (11.8, 3.6), (14.8, 6.0), (16.4, 10.4), (16.2, 16.0)]),
                  fill=255)
        base(d)
        _ell(dl, 8.9, 6.4, 0.8, 0.8)
        dl.line(_p([(12.4, 5.0), (14.6, 8.4), (15.0, 13.0)]), fill=255, width=int(0.8 * S))
    elif kind == 'Q':
        for x, y in ((3.4, 4.2), (6.6, 2.6), (10.0, 2.0), (13.4, 2.6), (16.6, 4.2)):
            _ell(d, x, y, 1.25, 1.25)
        d.polygon(_p([(3.6, 4.6), (6.2, 10.6), (6.6, 3.2), (8.8, 9.6), (10.0, 2.4), (11.2, 9.6), (13.4, 3.2),
                      (13.8, 10.6), (16.4, 4.6), (14.4, 12.2), (5.6, 12.2)]), fill=255)
        _ell(d, 10, 12.4, 4.6, 1.2)
        d.polygon(_p([(6.4, 12.4), (13.6, 12.4), (14.6, 16.0), (5.4, 16.0)]), fill=255)
        base(d)
        dl.line(_p([(5.6, 12.2), (14.4, 12.2)]), fill=255, width=int(0.9 * S))
    elif kind == 'K':
        _rect(d, 9.1, 0.6, 10.9, 5.2)
        _rect(d, 7.6, 1.8, 12.4, 3.4)
        d.polygon(_p([(10, 5.0), (12.6, 4.4), (16.4, 6.0), (16.2, 8.8), (13.6, 12.4), (6.4, 12.4), (3.8, 8.8),
                      (3.6, 6.0), (7.4, 4.4)]), fill=255)
        _ell(d, 10, 12.6, 4.6, 1.2)
        d.polygon(_p([(6.4, 12.6), (13.6, 12.6), (14.6, 16.0), (5.4, 16.0)]), fill=255)
        base(d)
        dl.line(_p([(10, 5.4), (10, 11.6)]), fill=255, width=int(0.9 * S))
        dl.line(_p([(5.6, 12.4), (14.4, 12.4)]), fill=255, width=int(0.9 * S))
    else:
        raise ValueError(kind)
    return m, l

import functools

@functools.lru_cache(maxsize=None)
def piece_codes(kind):
    """the 40 x 20 array of 2-bit codes (rows of 40)"""
    m, l = shape(kind)
    inner = m.filter(ImageFilter.MinFilter(2 * (S // 1) + 1))      # eroded by one unit: the fill
    # reduce: one output pixel covers S/2 x S canvas pixels
    def reduce(img):
        r = img.resize((OUT_W, OUT_H), Image.BOX)
        return [[r.getpixel((x, y)) for x in range(OUT_W)] for y in range(OUT_H)]
    M, I, L = reduce(m), reduce(inner), reduce(l)
    out = []
    for y in range(OUT_H):
        row = []
        for x in range(OUT_W):
            if M[y][x] < 110:
                v = 0
            elif I[y][x] < 128:
                v = 1
            elif L[y][x] >= 100:
                v = 3
            else:
                v = 2
            row.append(v)
        out.append(row)
    return out

KINDS = 'KQRBNP'
# colour maps: 2-bit code -> palette index (layout.PAL)
WHITE_MAP = (0, 1, 5, 1)
BLACK_MAP = (0, 1, 1, 8)

def preview(path, scale=4):
    from layout import PAL
    rgb = [tuple(v * 255 // 7 for v in c) for _, c in PAL]
    img = Image.new('RGB', (6 * OUT_W * scale // 1, 4 * OUT_H * scale), (0, 0, 0))
    for row, (sq, cmap) in enumerate(((2, WHITE_MAP), (3, WHITE_MAP), (2, BLACK_MAP), (3, BLACK_MAP))):
        for k, kind in enumerate(KINDS):
            codes = piece_codes(kind)
            for y in range(OUT_H):
                for x in range(OUT_W):
                    c = codes[y][x]
                    col = rgb[cmap[c]] if c else rgb[sq]
                    for dy in range(scale):
                        for dx in range(scale // 2 * 2):
                            img.putpixel(((k * OUT_W + x) * scale + dx, (row * OUT_H + y) * scale + dy), col)
    img = img.resize((img.width, img.height), Image.NEAREST)
    img.save(path)

if __name__ == '__main__':
    import sys
    preview(sys.argv[1] if len(sys.argv) > 1 else 'pieces.png')
