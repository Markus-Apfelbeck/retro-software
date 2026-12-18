#!/usr/bin/env python3
"""bookcheck.py - the gates of an opening book file (engine/data/book.bin) before it goes into a build.

    bookcheck.py BOOK.BIN [--walk PREFIXES.txt] [--booktree OUTPUT.txt]

Checks (each prints its count; any failure ends with exit status 1):
- format: the FBK2 header, every shared-ply count below 40 and not longer than the line before, every line at most
  40 plies, 0x88 squares, at most 4,096 bytes (fbk2.read and the size);
- legality: every move of every line legal in its position from the start (python-chess), no promotion;
- no repetition: no position (placement, side to move, castling, en passant) twice within a line, so a book line can
  never walk the game into a repetition;
- the lines end with an offered own move (a line ending with the opponent's move or a path-only move offers nothing
  there: harmless, but bytes spent for nothing; the 2026.1 book has 36 such lines);
- one offer a position (reported, not a failure for older books): the moves the walker offers in a position, over
  every line through it.

--walk writes PREFIXES.txt: every position of the book (each line's prefixes that end before an offered or matched
move) and, for each, one move off the book, as UCI move lists; with --booktree, the output of
`chessmsxh booktree BOOK.BIN PREFIXES.txt` is compared line by line with this file's model of book.asm's walker
(the first 16 offers, TIMER's low byte mod their count, the pick in the root list), at the harness's clocks.
"""
import argparse
import random
import sys

import chess

sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)))
import fbk2  # noqa: E402

CLOCKS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 100, 255]


def walk(book, game, timer):
    """book.asm's BOOK for the game (UCI moves from the start): the move it plays, or None."""
    side = "W" if len(game) % 2 == 0 else "B"
    if len(game) >= fbk2.MAXPLY:
        return None
    b = chess.Board()
    for u in game:
        b.push_uci(u)
    if b.legal_moves.count() == 1:
        return None                        # THINK plays an only move at once, before the book (RKIND 2)
    cand = []
    for line in book[side]:
        if len(line) <= len(game):
            continue
        if any(line[i][0] != game[i] for i in range(len(game))):
            continue
        mv, path = line[len(game)]
        if path:
            continue
        if len(cand) < 16:
            cand.append(mv)
    if not cand:
        return None
    pick = cand[(timer & 0xFF) % len(cand)]
    # the root list holds the legal moves; castling is the king's two-square move in both notations
    return pick if chess.Move.from_uci(pick) in b.legal_moves else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("book")
    ap.add_argument("--walk")
    ap.add_argument("--booktree")
    a = ap.parse_args()
    data = open(a.book, "rb").read()
    fail = 0
    try:
        bk = fbk2.read(data)
    except ValueError as e:
        print(f"format: FAIL {e}")
        return 1
    print(f"format: OK, {len(data)} bytes (limit {fbk2.MAXSIZE}), BOOKW {len(bk['W'])} lines, BOOKB {len(bk['B'])} lines")
    if len(data) > fbk2.MAXSIZE:
        print("size: FAIL")
        fail += 1
    illegal = reps = badend = 0
    offers = {}
    for side in ("W", "B"):
        for line in bk[side]:
            b = chess.Board()
            seen = {b.epd()}
            for i, (u, path) in enumerate(line):
                m = chess.Move.from_uci(u)
                if m not in b.legal_moves or m.promotion:
                    print(f"legality: FAIL {side} {' '.join(x for x, _ in line)} at ply {i}: {u}")
                    illegal += 1
                    break
                own = (i % 2 == 0) == (side == "W")
                if own and not path:
                    offers.setdefault((side, tuple(x for x, _ in line[:i])), set()).add(u)
                b.push(m)
                if b.epd() in seen:
                    print(f"repetition: FAIL {side} {' '.join(x for x, _ in line)} at ply {i}")
                    reps += 1
                seen.add(b.epd())
            own_last = ((len(line) - 1) % 2 == 0) == (side == "W")
            if not own_last or line[-1][1]:
                badend += 1
    multi = sum(1 for v in offers.values() if len(v) > 1)
    print(f"legality: {'OK' if not illegal else 'FAIL'} ({illegal} lines with an illegal move)")
    print(f"repetition: {'OK' if not reps else 'FAIL'} ({reps} repeated positions within a line)")
    print(f"line ends: {'OK' if not badend else 'FAIL'} ({badend} lines not ending with an offered own move)")
    print(f"offers: {len(offers)} positions with a book move, {multi} with more than one move offered")
    fail += illegal + reps + badend
    if a.walk:
        rnd = random.Random(20261218)
        pre = set()
        for side in ("W", "B"):
            for line in bk[side]:
                for i in range(len(line)):
                    pre.add(tuple(u for u, _ in line[:i]))
        out = []
        for p in sorted(pre, key=lambda s: (len(s), s)):
            out.append(p)
            b = chess.Board()
            for u in p:
                b.push_uci(u)
            mv = sorted(m.uci() for m in b.legal_moves if not m.promotion)
            if mv and not b.is_game_over():
                out.append(p + (rnd.choice(mv),))
        with open(a.walk, "w") as f:
            for p in out:
                f.write(" ".join(p) + "\n")
        print(f"walk: {len(out)} positions written to {a.walk}")
        if a.booktree:
            got = open(a.booktree).read().splitlines()
            if len(got) != len(out):
                print(f"booktree: FAIL {len(got)} lines for {len(out)} positions")
                return 1
            bad = hits = 0
            for p, g in zip(out, got):
                pre_s, res = g.split("\t")
                assert pre_s.split() == list(p), (pre_s, p)
                for item in res.split():
                    t, kind, mv = item.split(":")
                    want = walk(bk, list(p), int(t))
                    have = mv if kind == "1" else None
                    hits += have is not None
                    if want != have:
                        bad += 1
                        if bad <= 10:
                            print(f"booktree: DIFF {' '.join(p)} clock {t}: engine {have}, model {want}")
            print(f"booktree: {'OK' if not bad else 'FAIL'} ({len(out) * len(CLOCKS)} THINK calls, {hits} book moves, "
                  f"{bad} differences from the model)")
            fail += bad
    return 1 if fail else 0


if __name__ == "__main__":
    sys.exit(main())
