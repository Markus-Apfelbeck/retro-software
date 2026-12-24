#!/usr/bin/env python3
"""pieces: the six chess pieces of Willi's drawn boards, as shapes in light, for any size and any number of tones.

  python3 pieces.py SHEET.png        a sheet of all pieces in both colours, large, to look at

A turned piece is a profile: its radius at each height. Every point of it is lit as a turned solid of polished wood or
bone would be, from the upper left; the knight and the rook's and queen's crowns are flat shapes with a rounded edge. render() draws
a piece into a cell of w x h points (they need not be square) and returns the tone of every point: None outside, 0 the
outline, 1 (dark) to `tones` (light) inside. The machines' own scripts turn tones into their inks (amiga/art.py).

All shapes are drawn here, by numbers; nothing is taken from another set. Our own code, MIT licence.
"""
import math
import sys

# Heights run from 0 (the piece's foot) to 100, radii in the same unit. A pair of equal heights is a step.
FOOT = [(0, 29), (6, 30), (9, 28), (11, 24), (14, 24), (16, 22)]
SHAPES = {
    "pawn": {"turned": [(0, 25), (6, 26), (9, 24), (11, 20), (14, 20), (17, 15), (24, 10.5), (34, 8.5), (41, 9), (43, 15), (46, 15.5), (48, 11)],
             "ball": (59, 14.5)},
    "bishop": {"turned": FOOT + [(20, 15), (30, 10.5), (42, 9), (49, 10), (51, 17), (54, 17.5), (56, 11), (57, 13), (62, 16.5),
                                 (67, 17), (73, 14.5), (79, 9.5), (84, 4.5)], "ball": (87, 4.6), "slit": True},
    "rook": {"turned": FOOT + [(20, 18), (30, 15.5), (46, 15), (54, 17), (56, 22), (60, 23), (76, 23)], "crown": "rook"},
    "queen": {"turned": FOOT + [(20, 16), (32, 11.5), (46, 10), (54, 11), (56, 18), (59, 18.5), (61, 13), (63, 13), (70, 17), (76, 20)],
              "crown": "queen"},
    "king": {"turned": FOOT + [(20, 17), (32, 12.5), (46, 11), (52, 12), (53, 19), (57, 19.5), (59, 14), (61, 14), (68, 19), (73, 21.5), (76, 19), (79, 9)],
             "crown": "king"},
    "knight": {},
}
KNIGHT = [(-22, 17), (-20, 27), (-9, 41), (-5, 49), (-10, 48.5), (-15, 43), (-20, 42.5), (-26, 47), (-27.5, 53), (-20, 66), (-16.5, 77), (-13.5, 82),
          (-14, 93), (-6.5, 86), (4, 83), (14, 74), (21, 58), (23.5, 40), (22, 17)]
ORDER = ["pawn", "knight", "bishop", "rook", "queen", "king"]


def radius(profile, h):
    """The radius at height h and its slope there."""
    for (h0, r0), (h1, r1) in zip(profile, profile[1:]):
        if h0 <= h <= h1 and h1 > h0:
            return r0 + (r1 - r0) * (h - h0) / (h1 - h0), (r1 - r0) / (h1 - h0)
    return None


def inside(poly, x, y):
    c = False
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        if (y0 > y) != (y1 > y) and x < x0 + (x1 - x0) * (y - y0) / (y1 - y0):
            c = not c
    return c


def edge(poly, x, y):
    """The distance to the polygon's edge and the direction from there."""
    best = (1e9, 0, 0)
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        dx, dy = x1 - x0, y1 - y0
        t = max(0, min(1, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
        ex, ey = x0 + t * dx - x, y0 + t * dy - y
        d = math.hypot(ex, ey)
        if d < best[0]:
            best = (d, ex / (d or 1), ey / (d or 1))
    return best


LIGHT = (-0.52, 0.55, 0.66)


def lit(nx, ny):
    """The light on a surface whose normal leans by nx, ny."""
    n = math.hypot(nx, ny)
    if n > 0.999:
        nx, ny = nx / n * 0.999, ny / n * 0.999
    nz = math.sqrt(1 - nx * nx - ny * ny)
    d = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
    return max(0.0, d) * 0.86 + 0.14 + (max(0.0, d) ** 18) * 0.35


def rounded(poly, x, y, soft):
    if not inside(poly, x, y):
        return None
    d, ex, ey = edge(poly, x, y)
    k = max(0.0, 1 - d / soft)
    return lit(ex * k, ey * k)


def point(name, x, h):
    """The light at a point of a piece, or None outside."""
    s = SHAPES[name]
    if name == "knight":
        v = radius([(0, 29), (6, 30), (9, 28), (11, 24), (14, 24), (18, 22)], h)
        if v and abs(x) < v[0]:
            return lit(x / v[0], -v[1] * 0.5)
        v = rounded(KNIGHT, x, h, 13)
        if v is None:
            return None
        if math.hypot(x + 11.5, h - 69) < 2.9:                    # the eye
            return -1
        if -26 < x < -21 and abs(h - 51.5 - (x + 26) * 0.2) < 1.3:   # the mouth
            return -1
        m = 7 + 0.9 * math.sin(h / 2.4)                            # the mane's edge
        if h > 34 and abs(x - (m + (70 - h) * 0.16)) < 1.3 and h < 78:
            return v * 0.45
        return v
    if "ball" in s:
        c, r = s["ball"]
        d = math.hypot(x, h - c)
        if d < r:
            return lit(x / r, (h - c) / r)
    if s.get("crown") == "rook" and 70 <= h <= 84 and abs(x) < 23:
        if h > 76 and (7 < abs(x) < 13.5):
            return None
        if h > 76:
            return lit(x / 23, 0.35 if h > 81 else 0)
    if s.get("crown") == "queen" and h > 70:
        for tip, top, foot in ((-26, 88, -14), (-13.5, 93, -7), (0, 95, 0), (13.5, 93, 7), (26, 88, 14)):
            if math.hypot(x - tip, h - top) < 4.2:
                return lit((x - tip) / 4.2, (h - top) / 4.2)
            v = rounded([(foot - 6.8, 72), (tip, top), (foot + 6.8, 72)], x, h, 5)
            if v is not None:
                return v
        if h > 76:
            return None
    if s.get("crown") == "king" and h > 78:
        if (abs(x) < 2.86 and h < 102) or (abs(x) < 8.6 and 87.5 < h < 95.8):
            return lit(-0.3 if x < 0 else 0.35, 0.1)
    v = radius(s["turned"], h)
    if not v or abs(x) >= v[0]:
        return None
    if s.get("slit") and abs(x - 3 - (h - 70) * 0.45) < 1.5 and 63 < h < 78:
        return -1
    return lit(x / v[0], -max(-1.6, min(1.6, v[1])) * 0.45)


def render(name, w, h, tones=4, scale=None, cuts=None, top=1.0):
    """The tones of a w x h cell, row by row. scale: points across and down for one unit; top: the first row used."""
    n = 5
    sx, sy = scale or (w * 0.0125, (h - 3.0 - top) / 100.0)   # a foot's width of 3/4 of the cell
    cuts = cuts or [0.36, 0.60, 0.86]
    body = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            got, dark = [], 0
            for j in range(n):
                for i in range(n):
                    v = point(name, (x + (i + .5) / n - w / 2.0) / sx, (h - 2.0 - (y + (j + .5) / n)) / sy)
                    if v is not None:
                        got.append(max(v, 0))
                        dark += v < 0
            if len(got) * 2 > n * n:
                body[y][x] = -1 if dark * 2.4 > len(got) else sum(got) / len(got)
    at = lambda x, y: body[y][x] if 0 <= x < w and 0 <= y < h else None
    out = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = body[y][x]
            if v is None:
                if any(at(x + a, y + b) is not None for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out[y][x] = 0                    # the outline stands around the shape
            elif v < 0:
                out[y][x] = 0
            else:
                out[y][x] = 1 + sum(v > c for c in cuts[:tones - 1])
    return out


def main():
    from PIL import Image
    k, w, h = 8, 28, 28
    tones = [((0x10, 0x10, 0x18), (0x99, 0x88, 0x77), (0xcc, 0xbb, 0x99), (0xee, 0xdd, 0xbb), (0xff, 0xff, 0xee)),
             ((0x08, 0x08, 0x10), (0x22, 0x22, 0x33), (0x44, 0x44, 0x55), (0x66, 0x66, 0x88), (0xaa, 0xaa, 0xcc))]
    im = Image.new("RGB", (w * 6, h * 4))
    for r in range(4):
        for f, name in enumerate(ORDER):
            t = render(name, w, h)
            for y in range(h):
                for x in range(w):
                    c = (0xdd, 0xcc, 0xaa) if (r + f) % 2 else (0x66, 0x88, 0x99)
                    v = t[y][x]
                    im.putpixel((f * w + x, r * h + y), c if v is None else tones[r // 2][v])
    im.resize((w * 6 * k, h * 4 * k), 0).save(sys.argv[1])


if __name__ == "__main__":
    main()
