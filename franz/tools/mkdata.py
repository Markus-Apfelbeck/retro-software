#!/usr/bin/env python3
"""mkdata.py: writes asm/data.inc, the machine code's constants, from c/pst.h and c/position.c's values.

The piece-square tables go in as centipawn bytes, eight a rank, rank 1 first, middle game then end game. The side key is
a constant of the key generator (position.c, init_keys), worked out here so that make can use it as an immediate.
usage: mkdata.py > asm/data.inc"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))


def tables():
    with open(os.path.join(HERE, '..', 'c', 'pst.h'), encoding='utf-8') as f:
        text = f.read()
    for name in ('pst_mg', 'pst_eg'):
        body = text[text.index(name):]
        body = body[:body.index('};')]
        for kind in ('pawn', 'knight', 'king', 'bishop', 'rook', 'queen'):
            part = body[body.index(f'/* {kind} */'):]
            values = [int(v) for v in re.findall(r'-?\d+(?=,)', part[:part.index('}')])]
            assert len(values) == 64
            yield f'{name}_{kind}', values


def side_key():
    z = [0x5A, 0xC3, 0x1D, 0xE7]

    def byte():
        t = (z[0] << 3 ^ z[0]) & 0xFF
        t ^= t >> 2
        z[0], z[1], z[2], z[3] = z[1], z[2], z[3], (z[3] >> 5 ^ z[3] ^ t) & 0xFF
        return z[3] + z[1] & 0xFF

    for _ in range(4096):
        byte()
    other = [byte() for _ in range(256)]
    return [other[64 * plane + 32] for plane in range(4)]


def root_terms():
    """The addends of the root's piece tables (c/roottab.c), rounded to centipawns as there."""
    with open(os.path.join(HERE, '..', 'c', 'roottab.c'), encoding='utf-8') as f:
        text = re.sub(r'/\*.*?\*/', '', f.read(), flags=re.S)

    def numbers(name):
        body = text[text.index(f'{name}['):]
        return [int(v) for v in re.findall(r'-?\d+', body[body.index('=') + 1:body.index(';')])]

    def weight(name):
        return int(re.search(rf'#define {name} (\d+)', text)[1])

    base, near, post = numbers('base'), numbers('near_king'), numbers('outpost')
    cp = lambda v: v + 128 >> 8
    yield 'RTN', 'a knight, by the squares it reaches', [cp(weight('KNIGHT_SQUARE') * n + base[0]) for n in range(9)]
    yield 'RTB', 'a bishop', [cp(weight('BISHOP_SQUARE') * n + base[1]) for n in range(14)]
    yield 'RTRF', 'a rook, along the file', [cp(weight('ROOK_FILE_SQUARE') * n + base[2]) for n in range(8)]
    yield 'RTRR', 'and along the rank', [cp(weight('ROOK_RANK_SQUARE') * n) for n in range(8)]
    yield 'RTQ', 'a queen', [cp(weight('QUEEN_SQUARE') * n + base[3]) for n in range(28)]
    for i, piece in enumerate('NBRQ'):
        zone = [cp(v) for v in near[3 * i:3 * i + 3]]
        assert len(near) == 12
        yield f'RTNEAR{piece}', 'by the distance to the enemy king', [zone[2] if d <= 2 else zone[1] if d == 3 else zone[0] for d in range(8)]
    for i, piece in enumerate('NBRQ'):
        yield f'RTPOST{piece}', '', cp(post[i])


def main():
    print('; data.inc: written by tools/mkdata.py; do not edit.')
    k = side_key()
    print(f'ZSIDE0  EQU ${k[0]:02X}{k[1]:02X}       ; the side to move\'s key, its first two bytes')
    print(f'ZSIDE2  EQU ${k[2]:02X}{k[3]:02X}       ; and its last two')
    for name, values in tables():
        print(f'{name.upper()}')
        for r in range(0, 64, 8):
            print('        FCB ' + ','.join(str(v) for v in values[r:r + 8]))
    for name, what, values in root_terms():
        if isinstance(values, int):
            print(f'{name} EQU {values}')
        else:
            assert all(-128 <= v < 128 for v in values)
            print(f'{name:7} FCB ' + ','.join(str(v) for v in values) + f'       ; {what}')


if __name__ == '__main__':
    main()
