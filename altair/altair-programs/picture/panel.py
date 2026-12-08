#!/usr/bin/env python3
"""panel.py: the project's own drawing of the Altair 8800's front panel, for the overstrike print.

New software of 2026 by the calculator and computer museum project; MIT licence.

    python3 panel.py <out.png>

Drawn from the project's measurements of an 8800's front (the lamp and switch centres as fractions
of the panel's opening, measured on 21 Nov 2026 by the Altair exhibit's work; the opening is
2.53 : 1, the front with its frame 2.40 : 1). No photograph is traced or used. Paper is white: the
panel's face is left as paper and the lamps, switches, frame and nameplate are ink, so the print
reads as a drawing (a dark face would be all overstrikes and slow). The lamps show a running
machine: lit lamps are filled, dark ones rings.
"""
from __future__ import annotations

import sys

from PIL import Image, ImageDraw


STATUS_U = [0.1247, 0.1604, 0.1952, 0.2331, 0.2681, 0.3052, 0.3409, 0.3765, 0.4127, 0.4489]
DATA_U = [0.5739, 0.6106, 0.6650, 0.7008, 0.7375, 0.7916, 0.8270, 0.8637]  # D7 .. D0
ADDR_U = [0.2322, 0.2877, 0.3237, 0.3598, 0.4141, 0.4496, 0.4858, 0.5400,
          0.5743, 0.6108, 0.6645, 0.7006, 0.7373, 0.7921, 0.8276, 0.8641]  # A15 .. A0
WAIT_HLDA_U = [0.1220, 0.1590]
ROW_V = {"status": 0.1549, "addr": 0.3359, "switch": 0.5213, "control": 0.7019}
CONTROL_U = [0.2260, 0.3010, 0.3750, 0.4494, 0.5209, 0.5940, 0.6684, 0.7436]
POWER_U = 0.0575

# a running machine's moment: MEMR, M1 and WO lit, address 000400 octal, data 041 octal
LIT_STATUS = {2, 4, 8}
ADDRESS = 0o000400
DATA = 0o041
SWITCHES_UP = 0o000400


COLS, ROWS = 60, 15  # the print's cells (0.1 in x 1/6 in each: 6.0 x 2.5 in, 2.40 : 1)
CW, CH = 24, 40  # pixels per cell in the drawing


def main(out: str) -> None:
    """The drawing is made on the print's own cell grid: each lamp and switch sits in the cell
    nearest its measured place, so the converter gets clean cells (no dithering needed)."""
    im = Image.new("L", (COLS * CW, ROWS * CH), 255)
    d = ImageDraw.Draw(im)

    def cell(u: float, v: float) -> tuple[int, int]:
        # u, v: fractions of the opening; the opening is the print less a one-cell frame
        return 1 + round(u * (COLS - 2) - 0.5), 1 + round(v * (ROWS - 2) - 0.5)

    def fill(c: int, r: int, grey: int, h: int = 1) -> None:
        d.rectangle((c * CW, r * CH, (c + 1) * CW - 1, (r + h) * CH - 1), fill=grey)

    # the frame: a light line of cells round the print
    for c in range(COLS):
        fill(c, 0, 205)
        fill(c, ROWS - 1, 205)
    for r in range(ROWS):
        fill(0, r, 205)
        fill(COLS - 1, r, 205)

    def lamp(u: float, v: float, lit: bool) -> None:
        c, r = cell(u, v)
        fill(c, r, 0 if lit else 175)

    for k, u in enumerate(STATUS_U):
        lamp(u, ROW_V["status"], k in LIT_STATUS)
    for k, u in enumerate(DATA_U):
        lamp(u, ROW_V["status"], DATA >> (7 - k) & 1 == 1)
    for u in WAIT_HLDA_U:
        lamp(u, ROW_V["addr"], False)
    for k, u in enumerate(ADDR_U):
        lamp(u, ROW_V["addr"], ADDRESS >> (15 - k) & 1 == 1)

    def toggle(u: float, v: float, up: bool) -> None:
        c, r = cell(u, v)
        fill(c, r, 120)  # the nut
        fill(c, r - 1 if up else r + 1, 20)  # the bat

    for k, u in enumerate(ADDR_U):
        toggle(u, ROW_V["switch"], SWITCHES_UP >> (15 - k) & 1 == 1)
    for u in CONTROL_U:
        toggle(u, ROW_V["control"], False)
    toggle(POWER_U, ROW_V["control"], False)

    # the nameplate: a band across the foot of the face
    for c in range(1, COLS - 1):
        fill(c, ROWS - 3, 140)
    im.save(out)


if __name__ == "__main__":
    main(sys.argv[1])
