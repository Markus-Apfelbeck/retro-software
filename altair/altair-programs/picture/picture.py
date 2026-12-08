#!/usr/bin/env python3
"""picture.py: turns an image into overstrike picture data for the Altair Teletype programs.

New software of 2026 by the calculator and computer museum project; MIT licence.

    python3 picture.py <image> <out.inc> [--width 60] [--height 15] [--margin 6]
                       [--gamma 1.0] [--contrast 1.0] [--no-dither] [--preview out.png]

Technique after Hugh Pyle (https://hughpyle.com/ASR33/ and his ASR33 "asciiart" write-up, read
22 Nov 2026): each cell of the picture is a character or a few characters struck on the same spot;
the darkness of every candidate ("ink") is measured from its printed shape and the image's cells are
matched to the inks; the characters' weights are not a linear scale, so a small subset is used. The
project's own code: the measurement here renders the glyphs with a monospaced font (DejaVu Sans Mono), an
approximation of the 33's typewheel (a scanned table of a real 33's strikes is a desideratum).

The Teletype's cell is 0.1 in wide (10 characters an inch) and 1/6 in high (6 lines an inch), TOV
3.15-3.16: the image is resized to width x height cells at that aspect by the caller's choice of
the two numbers (an image 2.4 : 1 is 60 x 15 cells).

The output (ASM80 syntax) holds the label INKS (16 inks x 3 strikes, space = none) and the label
picture: per line a byte n and n bytes ink << 4 | (run - 1), a line of the margin's blanks first;
n = 0 ends it. The tool is deterministic: the same image and options give the same bytes.
"""
from __future__ import annotations

import argparse
import itertools
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
CELL_W, CELL_H = 20, 33  # one cell at 200 dpi: 0.1 in x 1/6 in
# the characters the inks are made of: a restricted set (after Pyle: a smaller subset works better)
CHARS = " .'-:=+*OXHM#W8"


def font(size: int = 30) -> ImageFont.FreeTypeFont:
    if not Path(FONT).exists():
        raise SystemExit(f"needs {FONT} (Debian: fonts-dejavu-core)")
    return ImageFont.truetype(FONT, size)


def glyph_mask(ch: str, f: ImageFont.FreeTypeFont) -> Image.Image:
    im = Image.new("L", (CELL_W, CELL_H), 0)
    if ch != " ":
        d = ImageDraw.Draw(im)
        d.text((CELL_W / 2, CELL_H * 0.62), ch, fill=255, font=f, anchor="ms")
    return im


def coverage(strikes: tuple[str, ...], masks: dict[str, Image.Image]) -> float:
    """The share of the cell the strikes cover together (overstruck ink does not add up)."""
    acc = Image.new("L", (CELL_W, CELL_H), 0)
    for s in strikes:
        acc = ImageChops.lighter(acc, masks[s])
    return sum(acc.getdata()) / (255 * CELL_W * CELL_H)


def measure_inks() -> list[tuple[tuple[str, ...], float]]:
    """Every single character and every pair and triple of the set, with its measured darkness."""
    f = font()
    masks = {c: glyph_mask(c, f) for c in CHARS}
    out = []
    singles = [c for c in CHARS if c != " "]
    cands: list[tuple[str, ...]] = [(" ",)]
    cands += [(c,) for c in singles]
    cands += list(itertools.combinations(singles, 2))
    cands += list(itertools.combinations(singles, 3))
    for c in cands:
        out.append((c, coverage(c, masks)))
    return out


def choose_inks(measured, n: int = 16) -> list[tuple[tuple[str, ...], float]]:
    """n inks spread evenly in darkness from paper to the darkest triple; for each target the ink of
    the fewest strikes within half a step (fewer strikes print faster), then the nearest."""
    top = max(v for _, v in measured)
    picked = [((" ",), 0.0)]
    for k in range(1, n):
        target = top * k / (n - 1)
        best = min(measured, key=lambda m: (abs(m[1] - target) > top / (n - 1) / 2, len(m[0]), abs(m[1] - target)))
        if best[0] not in [p[0] for p in picked]:
            picked.append(best)
        else:
            alt = sorted((m for m in measured if m[0] not in [p[0] for p in picked]), key=lambda m: abs(m[1] - target))
            picked.append(alt[0])
    picked.sort(key=lambda p: p[1])
    return picked


def to_cells(img: Image.Image, w: int, h: int, gamma: float, contrast: float, dither: bool, levels: list[float]) -> list[list[int]]:
    g = img.convert("L").resize((w, h), Image.Resampling.BOX)
    px = [[1.0 - g.getpixel((x, y)) / 255.0 for x in range(w)] for y in range(h)]  # darkness 0..1
    top = levels[-1]
    for y in range(h):
        for x in range(w):
            v = min(1.0, max(0.0, (px[y][x] - 0.5) * contrast + 0.5))
            px[y][x] = (v ** gamma) * top
    grid = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = px[y][x]
            i = min(range(len(levels)), key=lambda k: abs(levels[k] - v))
            grid[y][x] = i
            if dither:
                e = v - levels[i]
                for dx, dy, wt in ((1, 0, 7 / 16), (-1, 1, 3 / 16), (0, 1, 5 / 16), (1, 1, 1 / 16)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and yy < h:
                        px[yy][xx] += e * wt
    return grid


def encode(grid: list[list[int]], margin: int) -> list[list[int]]:
    """Each line as its RLE bytes, the margin's blanks first, trailing blanks dropped."""
    lines = []
    for row in grid:
        cells = [0] * margin + row
        while len(cells) > 1 and cells[-1] == 0:
            cells.pop()
        out = []
        i = 0
        while i < len(cells):
            j = i
            while j < len(cells) and cells[j] == cells[i] and j - i < 16:
                j += 1
            out.append(cells[i] << 4 | (j - i - 1))
            i = j
        lines.append(out)
    return lines


def inc_text(inks, lines, source: str, opts: str) -> str:
    t = [f"; Written by altair/altair-programs/picture/picture.py from {source} ({opts}). Do not edit.",
         "; INKS: 16 inks, the characters of strikes 1-3 (space: none), with the measured darkness.", "INKS:"]
    for strikes, v in inks:
        s = (list(strikes) + [" ", " "])[:3]
        t.append("        DB " + ",".join(f"{ord(c):03X}h" for c in s) + f"   ; [{''.join(s)}] {v:.3f}")
    t.append("; the picture: per line n, then n bytes ink<<4 | run-1; 0 ends")
    t.append("picture:")
    for ln in lines:
        b = [len(ln)] + ln
        for k in range(0, len(b), 16):
            t.append("        DB " + ",".join(f"{x:03X}h" for x in b[k:k + 16]))
    t.append("        DB 0")
    return "\n".join(t) + "\n"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("image")
    ap.add_argument("out")
    ap.add_argument("--width", type=int, default=60)
    ap.add_argument("--height", type=int, default=15)
    ap.add_argument("--margin", type=int, default=6)
    ap.add_argument("--gamma", type=float, default=1.0)
    ap.add_argument("--contrast", type=float, default=1.0)
    ap.add_argument("--no-dither", action="store_true")
    ap.add_argument("--preview")
    a = ap.parse_args()
    if a.margin + a.width > 72:
        raise SystemExit("wider than the Teletype's 72 columns")
    inks = choose_inks(measure_inks())
    levels = [v for _, v in inks]
    grid = to_cells(Image.open(a.image), a.width, a.height, a.gamma, a.contrast, not a.no_dither, levels)
    lines = encode(grid, a.margin)
    opts = f"{a.width} x {a.height}, margin {a.margin}, gamma {a.gamma}, contrast {a.contrast}, dither {not a.no_dither}"
    Path(a.out).write_text(inc_text(inks, lines, Path(a.image).name, opts))
    # what the program will print, as text: for the estimate and the preview
    chars = 0
    for row in grid:
        cells = [0] * a.margin + row
        for k in range(3):
            last = max((i + 1 for i, c in enumerate(cells) if (list(inks[c][0]) + [" ", " "])[k] != " "), default=0)
            if last:
                chars += last + 3
    data = sum(len(l) + 1 for l in lines) + 1 + 48
    print(f"{a.width} x {a.height} cells, {data} bytes of data, about {chars + 3 * len(grid)} characters: {(chars + 3 * len(grid)) / 10 / 60:.1f} min at 10 cps")
    if a.preview:
        from render import render_cells
        render_cells(grid, inks, a.margin).save(a.preview)


if __name__ == "__main__":
    main()
