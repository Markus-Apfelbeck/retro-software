#!/usr/bin/env python3
"""FEN -> the argument of CalcSim Chess IBM 5100 APL's SETUP (black pieces as underscored letters, here circled capitals)."""
import sys
U = {c: chr(0x24B6 + ord(c) - 65) for c in 'PNBRQK'}
def conv(fen):
    f = fen.split()
    sq = ''
    for ch in f[0]:
        if ch == '/': continue
        if ch.isdigit(): sq += '.' * int(ch)
        elif ch.isupper(): sq += ch
        else: sq += U[ch.upper()]
    assert len(sq) == 64
    cr = ''.join(x if x in f[2] else '-' for x in 'KQ') + ''.join(U[x.upper()] if x in f[2] else '-' for x in 'kq')
    ep = '--' if f[3] == '-' else f[3].upper()
    return f"{sq} {'W' if f[1] == 'w' else 'B'} {cr} {ep}"
if __name__ == '__main__':
    print(conv(' '.join(sys.argv[1:])))
