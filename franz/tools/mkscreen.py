#!/usr/bin/env python3
"""mkscreen.py > asm/screen.inc, mkscreen.py pictures > asm/pictures.asm: the program's pictures from the family's own drawings.

The font is CalcSim Chess NES's (nes/calcsim-chess-nes/tools/chess/font5x7.py), the pieces are the figurines of CalcSim Chess C64
(the same folder's src/gfx/glyph24b.a), both drawn for the project. A piece is 22 x 22 pixels of two bits: 0 the square, 1 dark,
2 light; White's from the outline form, Black's from the solid form."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
NES = os.path.join(HERE, '..', '..', 'nes', 'calcsim-chess-nes')
sys.path.insert(0, os.path.join(NES, 'tools', 'chess'))
sys.dont_write_bytecode = True
import font5x7  # noqa: E402

LIGHT, DARK, LIGHT_LAST, DARK_LAST = 1, 2, 3, 4         # palette entries, see program.asm, PALETTE
INK, PAPER = 5, 6
SIZE = 22


def fcb(values):
    for i in range(0, len(values), 16):
        yield '        FCB ' + ','.join(f'${v:02X}' for v in values[i:i + 16])


def figurines():
    with open(os.path.join(NES, 'src', 'gfx', 'glyph24b.a'), encoding='utf-8') as f:
        data = [int(v, 16) for v in re.findall(r'\$([0-9a-f]{2})(?=[,\n])', f.read().split('G24', 1)[1])]
    assert len(data) == 18 * 64
    planes = [[int.from_bytes(bytes(data[k * 64 + 3 * r:k * 64 + 3 * r + 3]), 'big') for r in range(21)] for k in range(18)]
    return [planes[3 * k:3 * k + 3] for k in range(6)]          # pawn, knight, bishop, rook, queen, king


def piece(dark, mask):
    out = []
    for r in range(-1, SIZE - 1):
        d, m = (dark[r], mask[r]) if 0 <= r < 21 else (0, 0)
        assert not m & 0x800001, 'a figurine is wider than a square'
        bits = 0
        for x in range(1, 1 + SIZE):
            bit = 1 << 23 - x
            bits = bits << 2 | (0 if not m & bit else 1 if d & bit else 2)
        out += list((bits << 4).to_bytes(6, 'big'))
    return out


def start():
    """SETB for the start position: squares and codes by slot in the order of the FEN, side, rights, e.p., clock."""
    square, code = [0x80] * 32, [0] * 32
    for side, ranks in ((16, (0x70, 0x60)), (0, (0x10, 0x00))):
        back = [6, 2, 5, 7, 3, 5, 2, 6]
        order = [(ranks[0] + f, back[f] if side else 1) for f in range(8)] + [(ranks[1] + f, 1 if side else back[f]) for f in range(8)]
        slot = side + 1
        for s, kind in order:
            at = side if kind == 3 else slot
            slot += kind != 3
            square[at], code[at] = s, kind + side // 2
    return square + code + [0, 15, 0x80, 0]


HELP = """CalcSim Chess CoCo 2026.2, engine Franz I
e2e4      from, to, ENTER
e7e8n     queening: q r b n (q may be left out)
<-        deletes

new       a new game
go        Franz takes the side to move
hand      both sides by hand
back      takes back two half-moves
save 1    keeps the game on the disk, 1 to 9
load 1    brings it back
time 30   seconds a move for Franz
flip      turns the board round
sound     on, off
tv        colours for a television or a monitor
F1        this page

BREAK     while Franz thinks: move now
RESET     the game goes on after it

Any key: back to the board"""


def pictures():
    """The block at $A000 in the screen's map: font, pieces, the help page. Returns the text and the addresses."""
    lines, at, address = ['; pictures.asm: written by tools/mkscreen.py; do not edit.', '        ORG $A000'], 0xA000, {}

    def put(name, values):
        nonlocal at
        address[name] = at
        lines.append(f'{name:7} EQU *')
        lines.extend(fcb(values))
        at += len(values)

    put('FONT', [int(r.replace('.', '0').replace('#', '1'), 2) << 3 for c in range(0x20, 0x7F) for r in font5x7.G[chr(c)]])
    figures = dict(zip((1, 2, 5, 6, 7, 3), figurines()))
    for kind, (outline, solid, mask) in sorted(figures.items()):
        for side, dark in ((0, outline), (8, solid)):
            put(f'PIC{kind + side}', piece(dark, mask))
    assert len(HELP.splitlines()) <= 21, 'the help page is longer than the screen'
    text = []
    for line in HELP.split('\n'):
        assert len(line) <= 48
        text += list(line.encode()) + [0]
    put('HELP', text + [0xFF])
    assert at <= 0xC000
    return '\n'.join(lines), address


def main():
    text, address = pictures()
    if sys.argv[1:] == ['pictures']:
        print(text)
        return
    print('; screen.inc: written by tools/mkscreen.py; do not edit.')
    print('; in the screen\'s map (pictures.asm): the font, characters $20 to $7E, eight rows of five dots from bit 7; the help page')
    print(f'FONT    EQU ${address["FONT"]:04X}')
    print(f'HELP    EQU ${address["HELP"]:04X}')
    print(f'HELPN   EQU {len(HELP.splitlines())}')
    print('; the pieces by code: 22 rows of 6 bytes')
    print('PIECES  FDB ' + ','.join(f'${address[f"PIC{c}"]:04X}' if f'PIC{c}' in address else '0' for c in range(16)))
    print('; two pixels of a piece on a square to one byte of the screen: 16 bytes for each colour of the square')
    print('PAIRS   EQU *')
    for square in (DARK, LIGHT, DARK_LAST, LIGHT_LAST):
        colour = (square, INK, PAPER, square)
        print('\n'.join(fcb([colour[i >> 2] << 4 | colour[i & 3] for i in range(16)])))
    print('START   EQU *')
    print('\n'.join(fcb(start())))


if __name__ == '__main__':
    main()
