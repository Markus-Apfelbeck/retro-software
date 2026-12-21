#!/usr/bin/env python3
"""mkscreen.py > asm/screen.inc: the program's pictures and texts tables from the family's own drawings.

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


def main():
    print('; screen.inc: written by tools/mkscreen.py; do not edit.')
    print('; the font: characters $20 to $7E, eight rows of five dots from bit 7')
    print('FONT    EQU *')
    for c in range(0x20, 0x7F):
        rows = [int(r.replace('.', '0').replace('#', '1'), 2) << 3 for r in font5x7.G[chr(c)]]
        print('\n'.join(fcb(rows)))
    print('; the pieces: 22 rows of 6 bytes, White\'s and Black\'s; PIECES by code')
    figures = dict(zip((1, 2, 5, 6, 7, 3), figurines()))
    for kind, (outline, solid, mask) in sorted(figures.items()):
        for side, dark in ((0, outline), (8, solid)):
            print(f'PIC{kind + side}')
            print('\n'.join(fcb(piece(dark, mask))))
    names = [f'PIC{c}' if c & 7 in figures else '0' for c in range(16)]
    print('PIECES  FDB ' + ','.join(names))
    print('; two pixels of a piece on a square to one byte of the screen: 16 bytes for each colour of the square')
    print('PAIRS   EQU *')
    for square in (DARK, LIGHT, DARK_LAST, LIGHT_LAST):
        colour = (square, INK, PAPER, square)
        print('\n'.join(fcb([colour[i >> 2] << 4 | colour[i & 3] for i in range(16)])))
    print('START   EQU *')
    print('\n'.join(fcb(start())))


if __name__ == '__main__':
    main()
