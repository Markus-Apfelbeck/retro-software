#!/usr/bin/env python3
"""netfiles.py NET.zn ROUTINE.bin OUT: the network's three files as the engine reads them (netev.asm, ENG_DATA ids 5 to 7).

NET.zn: a byte 32 and three more, 32 sums of the empty board, 768 rows (kind of man x 64 + square) of 32 bytes, 32 output tables of
256 bytes, and as many again for Black, which are not read. OUT.neta and OUT.netb hold sums 0-15 and 16-31, 16,384 bytes each: table k
in page k, and the rows from page 10h on, sum k of a row in the k-th page of the man's group (GROUP). OUT.netr is the routine (xnet.asm) with the empty board's sums in it."""
import sys

START = 12                                      # behind the routine's four entries
# the pages of a kind of man (P N B R Q K, then Black's) and his column in them: the ones that share a group share the high byte of their rows
GROUP = {1: (1, 0), 2: (1, 1), 3: (1, 2), 5: (1, 3), 7: (2, 0), 8: (2, 1), 9: (2, 2), 11: (2, 3), 4: (3, 0), 10: (3, 1), 0: (3, 2), 6: (3, 3)}


def place(row, k):
    """row's sum k (0-15) in a file: the address the routine finds it at, from the segment's start (xnet.asm MEN, SQL)"""
    group, column = GROUP[row >> 6]
    return ((group << 4) + k) * 256 + column * 64 + (row & 63)


def main(net, routine, out):
    d = open(net, 'rb').read()
    assert d[0] == 32 and len(d) >= 4 + 32 + 768 * 32 + 32 * 256
    rows, tabs = 4 + 32, 4 + 32 + 768 * 32
    for half, name in enumerate(('neta', 'netb')):
        f = bytearray(0x4000)
        for k in range(16):
            s = 16 * half + k
            f[k << 8:(k + 1) << 8] = d[tabs + 256 * s:tabs + 256 * (s + 1)]
            for r in range(768):
                f[place(r, k)] = d[rows + 32 * r + s]
        open(f'{out}.{name}', 'wb').write(f)
    c = bytearray(open(routine, 'rb').read())
    assert c[START:START + 32] == bytes(32), 'the sums have no room at the routine\'s START'
    c[START:START + 32] = d[4:36]
    open(f'{out}.netr', 'wb').write(c)


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
