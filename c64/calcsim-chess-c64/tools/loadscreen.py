#!/usr/bin/env python3
"""loadscreen: the boot loader's title screen (src/program/loadscr.a, included by src/chess64-boot.a).

The screen is PETSCII text in the C64's own character set (no new charset, no sprites): 40 x 25 screen codes and
their colour RAM nybbles, both run-length coded. Beside the line BUT STILL UNDER CONSTRUCTION stands a roadwork
barrier to its right, drawn from characters: a lamp, a board of yellow and black diagonal stripes (reversed spaces
in the two colours, the stripes stepping one column per row), two legs. Drawn here from scratch (clean room).
Sprites were tried and dropped: their DMA during the stock KERNAL serial load hung the load now and then
(docs/LESSONS.md).

The text is the approved text of 10 Dec 2026, unchanged; only its rows were chosen here. Each line is centred
in 40 columns ((40 - length) // 2 spaces before it).

Run-length code (decoded by RLDEC in chess64-boot.a): a byte below $FE is one value; $FE n v is the value v n times;
$FF ends the stream. Screen codes and colours never reach $FE.

usage: loadscreen.py OUT.a [NAME [SENTENCE [LOADING [plain]]]]
(2026.4) NAME replaces the release name of row 2: "CHESS64 LEO VII.1" writes src/program/loadscr-vii1.a, the 2026.3
screen that chess64-boot.a takes at LV 71, byte for byte.
(2026.8) An empty NAME leaves row 2 free: the loader writes the name there from src/program/release.a. SENTENCE, its two
lines separated by "|", replaces rows 5 and 6. SENTENCES below holds the one of each release that has its own.
(2026.10) LOADING replaces row 23; "plain" leaves out BUT STILL UNDER CONSTRUCTION and the barrier."""
import os, sys

TEXT = [  # (row, text): the approved lines, top to bottom; blank lines are simply not listed
    (2, "CHESS64 LEO VII.2"),                   # the release name, next to the title (LEO VI 12 Dec 2026; LEO VI.1 13 Dec; LEO VII 15 Dec; LEO VII.1 19 Dec; LEO VII.2 2026.4)
    (3, "==================="),
    (5, "MAYBE THE SECOND-BEST"),
    (6, "CHESS PROGRAM FOR THE C64."),
    (9, "BUT STILL UNDER CONSTRUCTION:"),
    (10, "SAME 1 MHZ, BUT NEW TRICKS."),
    (13, "(C) 2026 MARKUS APFELBECK"),
    (15, "INSPIRED BY AND DERIVED FROM"),       # (10 Dec: a blank row under the copyright line)
    (16, "MICROCHESS (C) 1976 PETER JENNINGS"),
    (18, "MIT LICENSE: USE IT, CHANGE IT, EVEN"),
    (19, "SELL IT. IF WE EVER MEET, THE WINE"),
    (20, "IS ON YOU."),
    (23, "LOADING"),
]
SENTENCES = {           # by the key given as SENTENCE
    "2026.8": "A CHESS PROGRAM FOR THE C64,|WITH A NEURAL NETWORK INSIDE.",
}
SIGN_ROW = 9            # the row of BUT STILL UNDER CONSTRUCTION: the barriers' boards are centred on it

TEXTCOL = 14            # light blue: the C64's text colour after power-on ("current colours")
LAMP, BAR, YEL, BLK, RED = 0x51, 0x42, 7, 0, 10   # screen codes: the ball, the vertical line; colours
REVSP = 0xa0            # a reversed space: a full cell in the colour RAM's colour
# the barrier, 4 columns x 6 rows, top row first: L the lamp (light red), Y / K full cells yellow / black, | a leg
# (the vertical-line character, black), . nothing
SIGN = [
    ".L..",
    "YYKK",
    "YKKY",
    "KKYY",
    "|..|",
    "|..|",
]
SIGN_TOP = SIGN_ROW - 2  # the board's middle row on the CONSTRUCTION line
SIGN_COLS = (35,)        # right of the line only (10 Dec): columns 35-38 (the line ends at column 33)


def scr(ch):
    """screen code of an ASCII capital, digit or sign in the upper-case/graphics set"""
    o = ord(ch)
    if 'A' <= ch <= 'Z':
        return o - 64
    if 32 <= o <= 63:
        return o
    raise ValueError(ch)


def screen():
    codes, cols = [32] * 1000, [TEXTCOL] * 1000
    for row, t in TEXT:
        c0 = (40 - len(t)) // 2
        for i, ch in enumerate(t):
            codes[row * 40 + c0 + i] = scr(ch)
    look = {'L': (LAMP, RED), 'Y': (REVSP, YEL), 'K': (REVSP, BLK), '|': (BAR, BLK)}
    for c0 in SIGN_COLS:
        for r, line in enumerate(SIGN):
            for c, ch in enumerate(line):
                if ch in look:
                    i = (SIGN_TOP + r) * 40 + c0 + c
                    assert codes[i] == 32, ('the sign over the text', r, c)
                    codes[i], cols[i] = look[ch]
    return codes, cols


def rle(data):
    out, i = [], 0
    while i < len(data):
        j = i
        while j < len(data) and data[j] == data[i] and j - i < 255:
            j += 1
        if j - i >= 4:
            out += [0xfe, j - i, data[i]]
        else:
            out += data[i:j]
        i = j
    return out + [0xff]


def emit(name, data):
    s = [name]
    for i in range(0, len(data), 16):
        s.append('\t!byte ' + ','.join(f'${x:02x}' for x in data[i:i + 16]))
    return '\n'.join(s)


def main():
    global SIGN_COLS
    out = sys.argv[1]
    if len(sys.argv) > 2:                      # (2026.4) another release name on row 2, the rest unchanged
        TEXT[:] = [(r, sys.argv[2] if r == 2 else t) for r, t in TEXT]
    if len(sys.argv) > 3:                      # (2026.8) another sentence on rows 5 and 6
        new = dict(zip((5, 6), SENTENCES.get(sys.argv[3], sys.argv[3]).split("|")))
        assert all(len(t) <= 40 for t in new.values())
        TEXT[:] = [(r, new.get(r, t)) for r, t in TEXT]
    if len(sys.argv) > 4:                      # (2026.10) another line on row 23, the time included
        assert len(sys.argv[4]) <= 40
        TEXT[:] = [(r, sys.argv[4] if r == 23 else t) for r, t in TEXT]
    if sys.argv[5:] == ['plain']:              # (2026.10) without BUT STILL UNDER CONSTRUCTION and its barrier
        TEXT[:] = [(r, t) for r, t in TEXT if r != SIGN_ROW]
        SIGN_COLS = ()
    codes, cols = screen()
    a, b = rle(codes), rle(cols)
    with open(out, 'w') as f:
        if len(sys.argv) > 2:
            f.write(f'; (release name "{sys.argv[2]}": tools/loadscreen.py {os.path.basename(out)} {" ".join(chr(34) + a + chr(34) for a in sys.argv[2:])})\n')
        f.write('; The boot loader\'s title screen, generated by tools/loadscreen.py (do not edit by hand; change the\n'
                '; generator and run it again). LSCR: the screen codes and LCOL: the colour RAM, both run-length coded\n'
                f'; ($FE n v = v n times, $FF the end; RLDEC in chess64-boot.a). Sizes: {len(a)} and {len(b)} bytes.\n')
        f.write(emit('LSCR', a) + '\n' + emit('LCOL', b) + '\n')
    print(f'screen {len(a)} B, colours {len(b)} B -> {out}')


if __name__ == '__main__':
    main()
