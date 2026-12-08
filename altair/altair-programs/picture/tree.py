#!/usr/bin/env python3
"""tree.py: the project's own Christmas tree for the Altair's Christmas card, drawn on the print's cell
grid (each cell one Teletype character, 0.1 in x 1/6 in).

New software of 2026 by the calculator and computer museum project; MIT licence.

    python3 tree.py <out.png>

Grey levels only: picture.py turns them into overstrikes. Three tiers of needles, darker on the
right as if lit from the left, a garland across each tier, baubles, a star, the trunk, snow on the
ground and falling. Lit from the right. Deterministic (the snow comes from a fixed pattern, not a random source).
"""
from __future__ import annotations

import sys

from PIL import Image, ImageDraw

COLS, ROWS = 36, 16
CW, CH = 24, 40


def main(out: str) -> None:
    im = Image.new("L", (COLS * CW, ROWS * CH), 255)
    d = ImageDraw.Draw(im)

    def fill(c: int, r: int, grey: int) -> None:
        if 0 <= c < COLS and 0 <= r < ROWS:
            d.rectangle((c * CW, r * CH, (c + 1) * CW - 1, (r + 1) * CH - 1), fill=grey)

    mid = COLS // 2
    # falling snow: a fixed scatter in the sky
    for c, r in [(3, 1), (8, 3), (12, 0), (24, 1), (4, 6), (1, 10), (6, 12), (9, 8), (2, 3)]:
        fill(c, r, 240)
    # the star
    fill(mid, 0, 0)
    fill(mid - 1, 1, 90)
    fill(mid, 1, 0)
    fill(mid + 1, 1, 90)
    # three tiers: (top row, rows, half width at the bottom)
    tiers = [(2, 4, 5), (5, 4, 9), (8, 6, 13)]
    for top, rows, half in tiers:
        for k in range(rows):
            r = top + k
            w = 1 + (half - 1) * k // (rows - 1)
            for c in range(mid - w, mid + w + 1):
                # light from the right: the left side darker (the later strikes of a line then end sooner)
                x = (c - (mid - w)) / (2 * w)
                fill(c, r, int(150 + 75 * x))
        # a garland: a light diagonal across the tier
        for k in range(rows):
            c = mid - half + 2 * k + 2 + (top % 3)
            fill(c, top + k, 215)
    # baubles: light on the dark side, dark on the light side
    for c, r, g in [(mid - 2, 4, 255), (mid + 2, 4, 0), (mid - 5, 7, 255), (mid + 4, 7, 0), (mid, 6, 0),
                    (mid - 9, 12, 255), (mid - 3, 11, 255), (mid + 4, 10, 0), (mid + 8, 12, 0), (mid + 1, 13, 0)]:
        fill(c, r, g)
    # the trunk
    for r in (14,):
        for c in range(mid - 1, mid + 2):
            fill(c, r, 90)
    # snow on the ground
    for c in range(2, COLS - 2):
        fill(c, 15, 232 if (c * 7) % 5 else 205)
    im.save(out)


if __name__ == "__main__":
    main(sys.argv[1])
