#!/usr/bin/env python3
"""tiles.py OUT.inc: the Ace's characters. The men are the Spectrum program's (../../../zx/calcsim-chess-zx/tools/pieces.py), the letters the cartridge's
(font.py), both drawn for our programs.

White's body is lit, Black's dark, on both kinds of square. A solid man in lit dots is White on a dark square and, with bit 7, Black on a light one; an
outline is Black on a dark square and, with bit 7, White on a light one. So 12 shapes of 4 characters do: TILES, codes 0-31 and 96-111, the kinds in
the order P N K B R Q, solid before outline, a shape's cells top left, top right, bottom left, bottom right.
Codes 112-127 are four marked squares, made while the program runs: the shape, and where GROUND lets it (not on the man nor on the dot beside him) the
mark's pattern. PATTERNS: the last move, the square taken, the cursor.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../zx/calcsim-chess-zx/tools'))
import font    # noqa: E402
import pieces  # noqa: E402

KINDS = 'PNKBRQ'


def shape(kind, outline):
    rows = (pieces.white if outline else pieces.black)(pieces.MASKS[kind])
    return [[int(v) for v in r] for r in rows]


def ground(g):
    """the dots reached from outside, less those that touch the man"""
    seen, todo = {(-1, -1)}, [(-1, -1)]
    while todo:
        y, x = todo.pop()
        for a, b in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if -1 <= a <= 16 and -1 <= b <= 16 and (a, b) not in seen and not (0 <= a < 16 and 0 <= b < 16 and g[a][b]):
                seen.add((a, b))
                todo.append((a, b))

    def free(y, x):
        return (y, x) in seen and all((a, b) in seen for a in range(max(0, y - 1), min(16, y + 2)) for b in range(max(0, x - 1), min(16, x + 2)))
    return [[int(free(y, x)) for x in range(16)] for y in range(16)]


def pattern(kind):
    def dot(y, x):
        if kind == 'taken':
            return (x + y) % 4 < 2
        if not (1 <= y < 15 and 1 <= x < 15):
            return False
        if kind == 'last':
            return (x + y) % 2 == 0
        return (y in (1, 2, 13, 14) or x in (1, 2, 13, 14)) and ((x - 1) // 2 + (y - 1) // 2) % 2 == 0
    return [[int(dot(y, x)) for x in range(16)] for y in range(16)]


def cells(g):
    return [int(''.join(map(str, g[8 * j + r][8 * i:8 * i + 8])), 2) for j in (0, 1) for i in (0, 1) for r in range(8)]


def letter(c):
    return [0] + [int('0' + r.replace('.', '0').replace('#', '1') + '0', 2) for r in font.G[c]]


def data(name, rows):
    out = [f'{name}:']
    for text, b in rows:
        assert len(b) in (8, 32)
        out += ['        DB      ' + ', '.join(f'0{v:02X}h' for v in b[i:i + 16]) + (f'    ; {text}' if i == 0 else '') for i in range(0, len(b), 16)]
    return out


if __name__ == '__main__':
    shapes = [(f'{k} {"outline" if o else "solid"}', shape(k, o)) for k in KINDS for o in (0, 1)]
    out = ['; made by tools/tiles.py (do not edit)'] + data('TILES', [(t, cells(g)) for t, g in shapes])
    out += data('GROUND', [(t, cells(ground(g))) for t, g in shapes]) + data('PATTERNS', [(k, cells(pattern(k))) for k in ('last', 'taken', 'cursor')])
    letters = [(chr(c), letter(chr(c))) for c in range(32, 96)]
    with open(sys.argv[1], 'w') as f:
        f.write('\n'.join(out) + '\n')
    with open(sys.argv[2], 'w') as f:
        f.write('\n'.join(['; made by tools/tiles.py (do not edit)'] + data('LETTERS', letters)) + '\n')
