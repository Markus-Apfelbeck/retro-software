#!/usr/bin/env python3
"""title: the title picture of Willi's drawn boards: a white king and a black knight on a board that goes off into the dark, and the name.

  python3 front/title.py OUT.png        to look at

picture() returns 256 rows of 320 inks from 0 to 15; what matters lies in rows 28 to 227, so that a screen of 200 rows shows those.
The men are pieces.py's shapes at a larger size, with their light spread over more tones by an ordered pattern. A machine's own
script turns the inks into its picture (amiga/intro_data.py). All drawn by numbers here; our own code, MIT licence.
"""
import os
import re
import sys

import fontread
import pieces

W, H = 320, 256
GROUND, FIELD, FIELD2, IVORY, STEEL, GOLD, WHITE, DIM = 0, 1, 2, 3, 9, 13, 14, 15      # IVORY has 6 tones, STEEL 4
COLOURS = [0x001, 0x112, 0x224, 0x322, 0x543, 0x875, 0xba8, 0xedb, 0xfff, 0x113, 0x235, 0x458, 0x89c, 0xfb3, 0xfff, 0x89b]
GROUPS = [0, 1, 1, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2, 4, 4, 4]     # the order in which the inks come out of the dark
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
HORIZON, NEAR = 122, 236


def board(p):
    """Squares in perspective, their light falling off with the distance and to the sides."""
    for y in range(HORIZON + 1, H):
        depth = 5200.0 / (y - HORIZON)
        for x in range(W):
            across = (x - 118) * depth / 1500.0
            light = min(1.0, max(0, y - HORIZON - 14) / 62.0) * max(0.0, 1 - ((x - 118) / 215.0) ** 2) * min(1.0, (H + 6 - y) / 40.0)
            if (int(across + 100) + int(depth / 14.0)) & 1:
                p[y][x] = FIELD2 if light * 16 > BAYER[y & 3][x & 3] + 3 else FIELD if light * 16 > BAYER[y & 3][x & 3] - 5 else GROUND
            else:
                p[y][x] = FIELD if light * 22 > BAYER[y & 3][x & 3] + 5 else GROUND


def man(p, name, cx, foot, size, first, tones, power):
    """A man of `size` rows whose foot stands on row `foot`: its shadow, then its tones."""
    k = size / 104.0
    for y in range(-7, 8):                              # the shadow falls to the right, away from the light
        for x in range(int(-40 * k), int(72 * k)):
            if ((x / k - 14) / 56.0) ** 2 + (y / 6.5) ** 2 < 1 and 0 <= cx + x < W:
                p[foot + y - 2][cx + x] = GROUND
    for y in range(foot - size - 4, foot + 1):
        for x in range(max(0, cx - size // 2), min(W, cx + size // 2)):
            got, dark, n = [], 0, 3
            for j in range(n):
                for i in range(n):
                    v = pieces.point(name, (x - cx + (i + .5) / n) / k, (foot - y - (j + .5) / n) / k)
                    if v is not None:
                        got.append(max(v, 0))
                        dark += v < 0
            if len(got) * 2 <= n * n:
                continue
            v = 0 if dark * 2 > len(got) else (sum(got) / len(got) / 1.25) ** power
            t = v * tones + (BAYER[y & 3][x & 3] - 7.5) / 16.0 - .1
            p[y][x] = first + max(0, min(tones - 1, int(t)))


def text(p, s, x, y, ink, k=1):
    """The board's own text face, at k = 2 with its corners rounded (each point looks at its four neighbours)."""
    font = fontread.load()
    for ch in s:
        w, rows = font[ch]
        on = lambda c, r: 0 <= r < 9 and 0 <= c < w and rows[r] >> (w - 1 - c) & 1
        for r in range(9):
            for c in range(w):
                for j in range(k):
                    for i in range(k):
                        v = on(c, r)
                        if k == 2:
                            a, b = on(c + (1 if i else -1), r), on(c, r + (1 if j else -1))
                            if a == b and a != v and on(c - (1 if i else -1), r) != a and on(c, r - (1 if j else -1)) != a:
                                v = a
                        if v:
                            p[y + r * k + j][x + c * k + i] = ink
        x += (w + 1) * k
    return x


# The sign the board's text face does not have, on its nine rows.
COPYRIGHT = ["..#####..", ".#.....#.", "#..###..#", "#.#...#.#", "#.#.....#", "#.#...#.#", "#..###..#", ".#.....#.", "..#####.."]


def line(p, s, x, y, ink):
    """A line of small text on the squares: the points around each letter are dark, so that the squares' dots leave it alone."""
    q = [[0] * W for _ in range(H)]
    if s[0] == "\u00a9":
        for r, row in enumerate(COPYRIGHT):
            for c, v in enumerate(row):
                q[y + r][x + c] = v == "#"
        text(q, s[1:], x + 9, y, 1)
    else:
        text(q, s, x, y, 1)
    for r in range(y - 1, y + 10):
        for c in range(x - 1, W - 1):
            if q[r][c]:
                p[r][c] = ink
            elif any(q[r + j][c + i] for j in (-1, 0, 1) for i in (-1, 0, 1)):
                p[r][c] = GROUND


LEFT = 184                                              # the writing's left edge
BAR = (LEFT, 206, 100, 2)                                # x, y, width, height: how much of the program has come from the disk


def named(what):
    """RELEASE or ENGINE from amiga/version.h, their one place."""
    with open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "amiga", "version.h")) as f:
        return re.search(r'^#define %s "(.*)"$' % what, f.read(), re.M).group(1)


LINES = [("Release %s," % named("RELEASE"), 140, DIM), ("driven by " + named("ENGINE"), 151, DIM),
         ("We get better", 172, WHITE), ("with every game", 183, WHITE),
         ("\u00a9 2026 by Markus Apfelbeck", 215, DIM)]


def picture():
    p = [[GROUND] * W for _ in range(H)]
    board(p)
    man(p, "knight", 142, 178, 104, STEEL, 4, .8)
    man(p, "king", 82, 218, 172, IVORY, 6, .9)
    text(p, "CalcSim", LEFT, 74, WHITE, 2)
    text(p, "Chess", LEFT, 96, WHITE, 2)
    text(p, "Amiga 500", LEFT + 1, 122, GOLD)
    for s, y, ink in LINES:
        line(p, s, LEFT + 1, y, ink)
    x, y, w, h = BAR
    for j in range(h):
        p[y + j][x:x + w] = [FIELD2] * w
    return p


def main():
    from PIL import Image
    im = Image.new("RGB", (W, H))
    im.putdata([tuple((COLOURS[v] >> s & 15) * 17 for s in (8, 4, 0)) for r in picture() for v in r])
    im.resize((W * 3, H * 3), 0).save(sys.argv[1])


if __name__ == "__main__":
    main()
