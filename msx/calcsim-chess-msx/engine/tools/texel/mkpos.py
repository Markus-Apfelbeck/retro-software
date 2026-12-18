#!/usr/bin/env python3
"""mkpos.py OUT [--pairs FILE...] [--labelled FILE...]: the training positions of the Texel tuner.

Two sources, both Xaver's own games (no foreign games or data):
  --pairs     the harness's game records ("G line k side result reason plies ... | opening | moves"); every
              position from ply 16 on (after the 8-move opening line) whose side to move is not in check, whose
              next move in the game is quiet (no capture, no promotion) and whose last move was not a capture
              (no position in the middle of an exchange), labelled with the game's result.
  --labelled  positions labelled by Stockfish 19 as a black box ("fen|sf_cp|sf_depth|result|source", sf_cp from
              the side to move, result from white's view; already filtered for quiet best moves, ply >= 16, no
              check, |sf_cp| <= 2000).
Output lines: "fen|result|sf|game", result from white's view (1, 0.5, 0), sf Stockfish's score from white's view
or "-" (none), game an identifier of the game: "L<opening line>:<match>:<side>" for a record (the hold-out split
groups by the opening line, which games of several matches share), the source file for a labelled position. A
position (FEN without the clocks) is kept once per pair of games with the same result (a mirrored pair, the same
game with colours exchanged, gives it once)."""
import argparse
import os

import chess


def from_pairs(path, out, seen):
    n = 0
    for line in open(path):
        if not line.startswith("G "):
            continue
        head, opening, moves = line.rstrip("\n").split(" | ")
        w = head.split()
        res = {"1-0": 1.0, "0-1": 0.0, "1/2-1/2": 0.5}.get(w[4])
        if res is None:
            continue
        parts = os.path.abspath(path).split(os.sep)
        match = parts[parts.index("out") - 1] if "out" in parts else os.path.basename(os.path.dirname(path))
        gid = f"L{int(w[1])}:{match}:{w[2]}"     # the opening line first: the hold-out split groups by it
        b = chess.Board()
        mv = moves.split()
        last_cap = False
        for i, u in enumerate(mv):
            m = chess.Move.from_uci(u)
            if i >= 16 and not last_cap and not b.is_check() and not b.is_capture(m) and not m.promotion:
                key = (gid.rsplit(":", 1)[0], " ".join(b.fen().split()[:4]), res)
                if key not in seen:
                    seen.add(key)
                    out.append(f"{b.fen()}|{res}|-|{gid}")
                    n += 1
            last_cap = b.is_capture(m)
            b.push(m)
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--pairs", nargs="*", default=[])
    ap.add_argument("--labelled", nargs="*", default=[])
    ap.add_argument("--sf", nargs="*", default=[],
                    help="Stockfish scores of record positions (fen|cp|depth|bestmove, cp from the side to move): a "
                         "scored position gets the score; one whose best move is a capture or promotion, or with "
                         "|cp| > 2000, is dropped (the labelled set's filters)")
    a = ap.parse_args()
    out, seen = [], set()
    np_ = 0
    for p in a.pairs:
        np_ += from_pairs(p, out, seen)
    if a.sf:
        import gzip
        sc = {}
        for p in a.sf:
            for line in (gzip.open(p, "rt") if p.endswith(".gz") else open(p)):
                fen, cp, _, best = line.rstrip("\n").split("|")
                sc[fen] = (int(cp), best)
        kept, drop = [], {"tactical": 0, "extreme": 0, "unscored": 0}
        for line in out:
            fen, res, _, gid = line.split("|")
            if fen not in sc:
                drop["unscored"] += 1
                continue
            cp, best = sc[fen]
            b = chess.Board(fen)
            m = chess.Move.from_uci(best)
            if b.is_capture(m) or m.promotion:
                drop["tactical"] += 1
                continue
            if abs(cp) > 2000:
                drop["extreme"] += 1
                continue
            kept.append(f"{fen}|{res}|{cp if b.turn == chess.WHITE else -cp}|{gid}")
        print(f"record positions scored: kept {len(kept)}, dropped {drop}")
        out, np_ = kept, len(kept)
    nl = 0
    for p in a.labelled:
        for line in open(p):
            fen, cp, _, res, src = line.rstrip("\n").split("|")[:5]
            b = chess.Board(fen)
            sfw = int(cp) if b.turn == chess.WHITE else -int(cp)
            out.append(f"{fen}|{float(res)}|{sfw}|{src}")
            nl += 1
    open(a.out, "w").write("\n".join(out) + "\n")
    print(f"{a.out}: {np_} positions from game records, {nl} labelled positions")


if __name__ == "__main__":
    main()
