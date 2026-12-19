#!/usr/bin/env python3
"""check_ftpe.py MG.a EG.a: the range check behind the tapered evaluation's difference table (FTP, since LEO V).

The engine keeps two running scores: SCORE, the middle game (mg), and SCOREE = eg - mg, the end game minus the middle
game. VTAB2 holds one byte per piece type and square, U = E + 128 with E = (eg value + eg table) - (mg value + mg
table); SETEND writes the kings' E from the two king tables. MAKE adds U[to] - U[from], a 9-bit difference that is
exact for any bytes, and SCADD/SCSUB add E or -E as a signed byte, so every E must lie in -127..127 (-E must fit a
signed byte as well). EVAL then multiplies SCOREE by up to 7: with at most 32 pieces |SCOREE| <= 32 x 127 = 4,064,
and 7 x 4,064 = 28,448 < 32,768, so the blend stays exact in 16 bits for every position.

The tool reads the middle-game and the end-game table files that the release assembles (leo/engine/pst-t11ks.a and
leo/engine/pst2-t11.a at the repository's root) and checks each E. Exit 0: all in range; exit 1: an entry is out of range, and the pair must
not be used with FTP. build.sh runs it."""
import re
import sys


def load(path):
    """the 512 table bytes (two pages, signed) and the VALx symbols of one table file"""
    vals, b = {}, []
    for line in open(path, encoding='latin-1'):
        code = line.split(';')[0]
        m = re.match(r'\s*(VAL[A-Z]+)\s*=\s*(-?\d+)', code)
        if m:
            vals[m.group(1)] = int(m.group(2))
        if '!byte' in code:
            b += [int(x, 16) for x in re.findall(r'\$([0-9a-fA-F]{2})', code)]
    assert len(b) == 512, f'{path}: {len(b)} table bytes, expected 512'
    return vals, [x - 256 if x > 127 else x for x in b]


def square_table(b, page, offset):
    """the 64 signed bytes of one table: 0x88 rows of 16, columns 0-7 at the given offset within the page"""
    return [b[page * 256 + offset + r * 16 + c] for r in range(8) for c in range(8)]


# per type: (mg value symbol, eg value symbol, page, offset), as PSTIX and PSTIX2 address them (tables.a)
TYPES = {'P': ('VALP', 'VALP', 0, 0x00), 'N': ('VALN', 'VALNE', 0, 0x08), 'B': ('VALB', 'VALBE', 0, 0x80),
         'R': ('VALR', 'VALRE', 0, 0x88), 'Q': ('VALQ', 'VALQE', 1, 0x00)}


def main():
    if len(sys.argv) != 3:
        print(__doc__.split('\n')[0])
        return 2
    mgv, mg = load(sys.argv[1])
    egv, eg = load(sys.argv[2])
    egv.setdefault('VALP', mgv['VALP'])         # the pawn's value is shared (PSTIX2)
    rng = {}
    for t, (vm, ve, page, off) in TYPES.items():
        e = [egv[ve] + y - mgv[vm] - x for x, y in zip(square_table(mg, page, off), square_table(eg, page, off))]
        rng[t] = (min(e), max(e))
    # the kings: the middle-game table at PSTK + $08, the end-game table at PSTK + $80; no material value
    e = [y - x for x, y in zip(square_table(mg, 1, 0x08), square_table(eg, 1, 0x80))]
    rng['K'] = (min(e), max(e))
    out = [t for t, (lo, hi) in rng.items() if lo < -127 or hi > 127]
    print('FTP differences: ' + ', '.join(f'{t} {lo}..{hi}' for t, (lo, hi) in rng.items())
          + (f'  OUT OF RANGE: {" ".join(out)}' if out else '  all in -127..127'))
    return 1 if out else 0


if __name__ == '__main__':
    sys.exit(main())
