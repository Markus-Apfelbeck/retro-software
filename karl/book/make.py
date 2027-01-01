#!/usr/bin/env python3
"""make.py TREE.jsonl KARL OUT.h: the opening book as a table of C numbers, from the tree that grow.py has grown.

A position of the tree gives the moves whose value, taken back from the ends of the tree by minimax, is within MARGIN centipawns of its best
one; the nearer to the best, the heavier. Only moves that were searched deeply count (grow.py). KARL is the engine itself, asked for the
positions' keys, so that the table fits the keys it will look up. Needs python-chess. Our own code, MIT licence.
"""
import json
import subprocess
import sys

import chess

MARGIN = 15
FULL = 600000           # grow.py's LONG


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    tree = {r["at"]: r["moves"] for r in map(json.loads, open(sys.argv[1]))}
    value = {}
    for k in sorted(tree, key=lambda k: -int(k.rsplit(" ", 1)[1])):     # the latest positions first
        value[k] = {u: -max(value[c].values()) if c in value else s for u, (s, n, c) in tree[k].items() if n == FULL or c in value}
    best = {}           # by position without its ply: of two visits the one that looks deeper, which is the earlier
    for k in sorted(tree, key=lambda k: int(k.rsplit(" ", 1)[1])):
        best.setdefault(k.rsplit(" ", 1)[0], value[k])
    epds = sorted(best)
    asked = "".join("position fen %s 0 1\nkey\n" % e for e in epds) + "quit\n"
    out = subprocess.run([sys.argv[2]], input=asked, capture_output=True, text=True, check=True).stdout
    keys = [line.split()[1] for line in out.split("\n") if line.startswith("key ")]
    assert len(keys) == len(epds) == len(set(keys)), "two positions with one key"
    lines = []
    for key, e in sorted(zip(keys, epds)):
        b, m = chess.Board(e + " 0 1"), best[e]
        top = max(m.values())
        for u, v in sorted(m.items(), key=lambda x: -x[1]):
            if v < top - MARGIN:
                break
            move = chess.Move.from_uci(u)
            assert move in b.legal_moves and not move.promotion
            lines.append("{ 0x%sUL, %d, %d }," % (key, move.from_square << 6 | move.to_square, MARGIN + 1 - (top - v)))
    with open(sys.argv[3], "w") as f:
        f.write("/* The opening book: %d moves in %d positions, by key. Written by book/make.py from Karl's own searches alone\n"
                " * (book/grow.py); do not edit. Our own work, MIT licence. */\n#define BOOK_MOVES %d\n" % (len(lines), len(epds), len(lines)))
        for i in range(0, len(lines), 4):
            f.write(" ".join(lines[i:i + 4]) + "\n")
    print(len(epds), "positions,", len(lines), "moves")


main()
