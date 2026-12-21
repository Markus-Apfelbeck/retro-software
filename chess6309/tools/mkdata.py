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


def main():
    print('; data.inc: written by tools/mkdata.py; do not edit.')
    k = side_key()
    print(f'ZSIDE0  EQU ${k[0]:02X}{k[1]:02X}       ; the side to move\'s key, its first two bytes')
    print(f'ZSIDE2  EQU ${k[2]:02X}{k[3]:02X}       ; and its last two')
    for name, values in tables():
        print(f'{name.upper()}')
        for r in range(0, 64, 8):
            print('        FCB ' + ','.join(str(v) for v in values[r:r + 8]))


if __name__ == '__main__':
    main()
