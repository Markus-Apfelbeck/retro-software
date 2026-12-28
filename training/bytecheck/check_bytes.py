#!/usr/bin/env python3
"""check_bytes.py [--sums H] [--mirror] DIR NET...: does every sum of a network stay inside its byte?

On an 8-bit processor, and four at a time on the 68000, the sums of the first layer are bytes. One that leaves 0..255 wraps round, and the engine takes a won
position for a lost one. The error on training rows does not show it, because such boards are rare there.

DIR holds game.fen, q2.fen, q3.fen, qq.fen, q5.fen and heavy.fen (make_positions.py). NET is either the header that nettrain8.c writes, with
the line NET_OFFSET of window8.c, or the trainers' floats NAME.net with the offsets as text in NAME.net.off. A clip has 48 units.
For each class the table gives the positions in which a sum of either side's view leaves its byte, and at the end the farthest distance outside.
Exit status 0 only if there is none.

--mirror: the board is mirrored so that the own king stands on the files a to d, as with the trainers' -DMIRROR.
Networks with king zones or two sets of output weights are not covered. Needs numpy.

SPDX-License-Identifier: MIT"""
import argparse
import os
import re
import sys

import numpy as np

CLASSES = ("game", "q2", "q3", "qq", "q5", "heavy")
UNITS = 48


def views(fen, mirror):
    """The rows that are on for White's view and for Black's: 64 kind + square, the own men first."""
    men = []
    for i, row in enumerate(fen.split()[0].split("/")):
        file = 0
        for x in row:
            if x.isdigit():
                file += int(x)
            else:
                men.append(("PNBRQKpnbrqk".index(x), (7 - i) * 8 + file))
                file += 1
    for black in (0, 1):
        seen = [((k + 6 * black) % 12, s ^ 56 * black) for k, s in men]
        king = next(s for k, s in seen if k == 5)
        turn = 7 if mirror and king & 4 else 0
        yield [64 * k + (s ^ turn) for k, s in seen]


def load(name, sums):
    """The weights, and the value of each sum's byte on an empty board."""
    if name.endswith(".h"):
        text = open(name).read()

        def numbers(what):
            return [int(x) for x in re.findall(r"-?\d+", re.search(r"#define " + what + r"\(X\)(.*)", text)[1])]
        rows = re.search(r"#ifdef NET_ROWS\n(.*?)#endif", text, re.S)[1].strip().split("\n")
        weight = np.array([[int(x) for x in re.findall(r"-?\d+", row)] for row in rows])
        start, offset = np.array(numbers("NET_BIAS")), np.array(numbers("NET_OFFSET"))
    else:
        whole = np.floor(np.fromfile(name, "<f4")[:769 * sums].astype(float) * UNITS + 0.5).astype(int)
        weight, start = whole[:768 * sums].reshape(768, sums), whole[768 * sums:]
        offset = np.array(open(name + ".off").read().split(), int)
    assert weight.shape == (768, sums) and len(start) == len(offset) == sums, (weight.shape, len(start), len(offset))
    return weight, start + offset


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("dir")
    parser.add_argument("net", nargs="+")
    parser.add_argument("--sums", type=int, default=64)
    parser.add_argument("--mirror", action="store_true")
    a = parser.parse_args()
    boards = {c: [list(views(line, a.mirror)) for line in open(os.path.join(a.dir, c + ".fen")) if line.strip()] for c in CLASSES}
    clean = True
    print("| network | " + " | ".join(CLASSES) + " | farthest outside |")
    for name in a.net:
        weight, start = load(name, a.sums)
        cells, farthest = [], 0
        for c in CLASSES:
            bad = 0
            for board in boards[c]:
                sums = [start + weight[rows].sum(0) for rows in board]
                out = max(max(int(s.max()) - 255, -int(s.min())) for s in sums)
                bad += out > 0
                farthest = max(farthest, out)
            cells.append("%d (%.2f %%)" % (bad, 100 * bad / len(boards[c])))
            clean &= not bad
        print("| %s | %s | %d |" % (os.path.basename(name), " | ".join(cells), farthest), flush=True)
    return 0 if clean else 1


if __name__ == "__main__":
    sys.exit(main())
