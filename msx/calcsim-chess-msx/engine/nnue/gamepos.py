#!/usr/bin/env python3
"""gamepos.py OUT FILE...: positions for the network's data from the harness's game files (chessmsxh pairs "G" lines).

Per game: every third position from ply 16 on (ply 16, 19, 22, ...), the side to move not in check; each position
(board, side, castling, e.p.) once over all games. Out: fen|result (white's: 1, 0.5, 0)|source, where source names
the match, the opening line and the game, so that the data can be split by game."""
import os
import sys

import chess

RES = {"1-0": 1.0, "0-1": 0.0, "1/2-1/2": 0.5}


def main():
    out, files = sys.argv[1], sys.argv[2:]
    seen, n = set(), 0
    with open(out, "w") as fo:
        for f in files:
            match = f.split("/matches/")[1].split("/")[0] if "/matches/" in f else os.path.basename(f)
            for line in open(f):
                if not line.startswith("G "):
                    continue
                head, name, mv = line.rstrip("\n").split(" | ")
                h = head.split()
                if h[4] not in RES:
                    continue
                b = chess.Board()
                for ply, u in enumerate(mv.split()):
                    if ply >= 16 and (ply - 16) % 3 == 0 and not b.is_check():
                        k = " ".join(b.fen().split()[:4])
                        if k not in seen:
                            seen.add(k)
                            fo.write(f"{b.fen()}|{RES[h[4]]}|{match}:{h[1]}:{h[2]}\n")
                            n += 1
                    b.push_uci(u)
    print(f"{n} positions", file=sys.stderr)


if __name__ == "__main__":
    main()
