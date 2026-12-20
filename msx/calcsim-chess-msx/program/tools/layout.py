#!/usr/bin/env python3
"""layout: the screen layout and palette of CalcSim Chess MSX, the one source for the program (layout.inc,
written by assets.py). Every number on the screen comes from here.

SCREEN 7 (the V9938's GRAPHIC 6): 512 x 212 pixels, 4 bits per pixel, a pixel half as wide as it is tall."""

W, H = 512, 212

# Palette: 16 entries of the V9938's 9-bit colour (R, G, B, each 0-7). Scheme A of CalcSim Chess C64 LEO II:
# white and orange squares, a brown frame, bold pieces; light-blue last-move brackets, green hint brackets.
PAL = [
    ('TRANS',  (0, 0, 0)),   # 0  the atlas's transparent code (LMMM TIMP); never drawn on screen
    ('BLACK',  (0, 0, 0)),   # 1  piece outlines, text
    ('LIGHT',  (7, 7, 6)),   # 2  light squares (warm white)
    ('DARK',   (6, 3, 1)),   # 3  dark squares (orange)
    ('FRAME',  (3, 2, 0)),   # 4  the frame (brown)
    ('WHITE',  (7, 7, 7)),   # 5  white piece fill, frame text
    ('LBLUE',  (3, 5, 7)),   # 6  last-move brackets
    ('GREEN',  (1, 6, 1)),   # 7  hint brackets, legal-target dots
    ('GREY',   (5, 5, 5)),   # 8  clock bars
    ('YELLOW', (7, 7, 2)),   # 9  the key block
    ('PANEL',  (7, 7, 7)),   # 10 panel paper
    ('DGREY',  (2, 2, 2)),   # 11 black-piece detail lines, menu shadow
    ('MENU',   (6, 6, 5)),   # 12 the menu bar
    ('RED',    (6, 1, 1)),   # 13 check marker, errors
    ('CURSOR', (1, 3, 7)),   # 14 the keyboard cursor
    ('SEL',    (5, 7, 3)),   # 15 the selected piece's square
]
C = {name: i for i, (name, _) in enumerate(PAL)}

# Board: 8 x 8 squares of 40 x 20 pixels (20 x 20 physical: square on the screen).
SQW, SQH = 40, 20
BX, BY = 16, 19              # top-left of a8 (white at the bottom)
BW, BH = 8 * SQW, 8 * SQH    # 320 x 160
# Frame strip left of the board (rank digits) and below it (file letters).
RANKX = 4                    # the rank digit's x
FILEY = BY + BH + 1          # 180: the file letters' top
# Menu bar
MENUH = 17                   # one kanji row (16) + a shadow line
# Panel right of the board
PX, PW = BX + BW + 8, W - (BX + BW + 8) - 4   # 344 .. 507 (164 px)
PY = BY
LINEH = 12                   # Latin line height (11-row cell + 1)
JLINEH = 16                  # a line with kanji (16-row ROM glyphs)
# Key block (two Latin rows or one kanji row) under the file letters
KEYY = 191
KEYH = H - KEYY               # 21: two Latin rows (10 each) or one kanji row

BARH = 16                    # the panel's bars (clocks, status): one kanji row
# Panel, from the top: Black's clock bar, the move list (7 lines of 12), the level and CPU lines, the status bar,
# White's clock bar
P_MOVEY = PY + BARH + 2
P_MOVEN = 7
P_INFOY = PY + BH - 2 * BARH - 2 * LINEH - 2
P_STATY = PY + BH - 2 * BARH
P_WCLKY = PY + BH - BARH

# Off-screen VRAM (page 1, y 256-511): the piece atlas and the drag / glide save-under
ATLAS_Y = 256                # 12 pieces of 40 x 20 in one row of 480 pixels: white K Q R B N P, black K Q R B N P
SAVE_Y = 276                 # save-under for a moving piece (48 x 28)
