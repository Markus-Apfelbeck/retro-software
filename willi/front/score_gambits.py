#!/usr/bin/env python3
"""score_gambits: checks gambits.txt with Stockfish 19, run as a program over UCI alone.

  python3 score_gambits.py STOCKFISH [DEPTH]      writes gambits-scores.txt

For each line: legal by python-chess; the value of the position after the offer for the side that gives, and what the
giver's own moves of the line cost in all against the best move each time (centipawns, one thread, 64 MB, table cleared).
A line whose giver stands below LIMIT is an error: it has to leave gambits.txt. Only scores are taken from the engine.
Our own code, MIT licence.
"""
import os
import sys

import chess
import chess.engine

HERE = os.path.dirname(os.path.abspath(__file__))
LIMIT = -90


def main():
    depth = int(sys.argv[2]) if len(sys.argv) > 2 else 20
    out, bad = ["# name | giver | value after the offer | cost of the giver's moves in all, centipawns, Stockfish 19 at depth %d" % depth], 0
    with chess.engine.SimpleEngine.popen_uci(sys.argv[1]) as e:
        e.configure({"Threads": 1, "Hash": 64})

        def value(board, who):
            return e.analyse(board, chess.engine.Limit(depth=depth), game=object())["score"].pov(who).score(mate_score=10000)

        seen = {}

        def cached(board, who):
            k = (board.epd(), who)
            if k not in seen:
                seen[k] = value(board, who)
            return seen[k]
        for line in open(os.path.join(HERE, "gambits.txt")):
            if line.startswith("#") or not line.strip():
                continue
            name, moves = [f.strip() for f in line.split("|")][:2]
            b, cost, giver = chess.Board(), 0, len(moves.split()) % 2 == 1
            for i, san in enumerate(moves.split()):
                own = b.turn == giver and i >= 2
                before = cached(b, giver) if own else 0
                b.push_san(san)
                if own:
                    cost += max(0, before - cached(b, giver))
            v = cached(b, giver)
            out.append("%s | %s | %+d | %d" % (name, "White" if giver else "Black", v, cost))
            print(out[-1], "" if v >= LIMIT else "   <-- BELOW THE LIMIT", flush=True)
            bad += v < LIMIT
    with open(os.path.join(HERE, "gambits-scores.txt"), "w") as f:
        f.write("\n".join(out) + "\n")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
