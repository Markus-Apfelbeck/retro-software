#!/usr/bin/env python3
"""fen2rec.py OUT < FENS: positions as the trainers' 32-byte records, without a value, for their argument PULLED.

The record is described in rows/README.md. Score 0 and result 1 are written, but the trainer never reads them for these rows: only the pull that keeps the sums
inside their bytes sees the positions.

SPDX-License-Identifier: MIT"""
import struct
import sys

MEN = "PNBRQKpnbrqk"


def record(fen):
    board, side = fen.split()[:2]
    occupied, men = bytearray(8), []
    for rank, row in enumerate(reversed(board.split("/"))):
        file = 0
        for x in row:
            if x.isdigit():
                file += int(x)
                continue
            square = 8 * rank + file
            occupied[square >> 3] |= 1 << (square & 7)
            men.append(MEN.index(x))
            file += 1
    packed = bytearray(16)
    for i, man in enumerate(men):
        packed[i >> 1] |= man << (4 if i & 1 else 0)
    return struct.pack("<8s16shBBB3s", bytes(occupied), bytes(packed), 0, 1, "wb".index(side), 0, bytes(3))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    n = 0
    with open(sys.argv[1], "xb") as out:        # an existing file is never written over
        for line in sys.stdin:
            if line.strip():
                out.write(record(line))
                n += 1
    print(n, "records")
