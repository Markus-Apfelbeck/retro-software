#!/usr/bin/env python3
"""render.py: draws what a Teletype ASR-33 would put on paper from the bytes it received.

New software of 2026 by the calculator and computer museum project; MIT licence.

    python3 render.py <transcript.bin> <out.png>
    python3 render.py --tape <punched.bin> <out.png>


For looking at the programs' output (the committed goldens) before the exhibit's Teletype exists.
The paper rules (TOV = Teletype Section 574-100-101TC): 72 columns, 10 an inch, 6 lines an inch
(3.15-3.16), upper-case foldover of 60h-7Eh (3.16), every character past the 72nd struck at the 72nd;
CR to the left margin, LF one line down; overstruck characters add their ink. The 8th bit is ignored.
The glyphs are DejaVu Sans Mono's, an approximation of the typewheel.
"""
from __future__ import annotations

import sys

from PIL import Image, ImageChops, ImageDraw

from picture import CELL_H, CELL_W, font, glyph_mask

MARGIN = 20


def paper(strikes: dict[tuple[int, int], list[str]], lines: int) -> Image.Image:
    f = font()
    masks: dict[str, Image.Image] = {}
    w = 72 * CELL_W + 2 * MARGIN
    h = max(1, lines) * CELL_H + 2 * MARGIN
    ink = Image.new("L", (w, h), 0)
    for (line, col), chars in strikes.items():
        cell = Image.new("L", (CELL_W, CELL_H), 0)
        for c in chars:
            if c not in masks:
                masks[c] = glyph_mask(c, f)
            cell = ImageChops.add(cell, masks[c].point(lambda v: v * 0.8))
        x, y = MARGIN + col * CELL_W, MARGIN + line * CELL_H
        region = ink.crop((x, y, x + CELL_W, y + CELL_H))
        ink.paste(ImageChops.add(region, cell), (x, y))
    out = Image.new("RGB", (w, h), (246, 242, 230))
    dark = Image.new("RGB", (w, h), (30, 30, 40))
    return Image.composite(dark, out, ink)


def render_bytes(data: bytes) -> Image.Image:
    strikes: dict[tuple[int, int], list[str]] = {}
    line = col = 0
    for b in data:
        v = b & 0x7F
        if v == 0x0D:
            col = 0
        elif v == 0x0A:
            line += 1
        elif 0x20 <= v <= 0x7E:
            if v >= 0x60:
                v -= 0x20
            if v != 0x20:
                strikes.setdefault((line, min(col, 71)), []).append(chr(v))
            col += 1
    return paper(strikes, line + 1)


def render_cells(grid, inks, margin: int) -> Image.Image:
    strikes = {}
    for y, row in enumerate(grid):
        for x, i in enumerate(row):
            chars = [c for c in inks[i][0] if c != " "]
            if chars:
                strikes[(y, margin + x)] = chars
    return paper(strikes, len(grid))


def render_tape(data: bytes, pitch: int = 16) -> Image.Image:
    """Punched 8-level tape (1 in wide, 10 rows an inch): channel 1 at the top, the start on the left,
    the feed holes between channels 3 and 4 (TOV PDF p. 20, Figure 12's tape)."""
    w = len(data) * pitch + 2 * pitch
    h = 11 * pitch
    im = Image.new("RGB", (w, h), (236, 222, 170))
    d = ImageDraw.Draw(im)
    ys = [pitch * (1 + k + (1 if k >= 3 else 0)) + pitch // 2 for k in range(8)]
    feed = pitch * 4 + pitch // 2
    for i, b in enumerate(data):
        x = pitch * (1 + i) + pitch // 2
        d.ellipse((x - 2, feed - 2, x + 2, feed + 2), fill=(40, 40, 40))
        for k in range(8):
            if b >> k & 1:
                r = pitch * 0.36
                d.ellipse((x - r, ys[k] - r, x + r, ys[k] + r), fill=(40, 40, 40))
    return im


if __name__ == "__main__":
    if sys.argv[1] == "--tape":
        render_tape(open(sys.argv[2], "rb").read()).save(sys.argv[3])
    else:
        render_bytes(open(sys.argv[1], "rb").read()).save(sys.argv[2])
