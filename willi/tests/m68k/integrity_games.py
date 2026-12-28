#!/usr/bin/env python3
"""integrity_games: the command files of integrity.py, one for each seed (needs python-chess, on the host only).

  python3 tests/m68k/integrity_games.py --lines OPENINGS --games GAMES.jsonl --out DIR --seeds 1-4 [--searches N] [--reported]

A part holds whole recorded games, replayed with a search at each move; games played on by the engine from an opening line, now and
then with another move; and positions of the kinds that integrity.py names, met in recorded and in random games. --reported puts the
position of 26 December 2026 and made-up ways to it in front. Every position carries python-chess's count of its legal moves.

integrity_short.txt beside this file is a short part, which build.sh runs.

Our own code, MIT licence.
"""
import argparse
import json
import os
import random

import chess

REPORTED = "2R3k1/5b2/8/3pPp2/3P1p2/7P/1r4P1/5K2 b - - 0 1"
WANTED = "cdercpnki"
# kind m, extreme material, is only in a pool (integrity_material.py), for --kinds


def kinds(b, move, was_castling):
    """What the position after `move` is an example of."""
    k = set()
    king = b.king(b.turn)
    if b.is_check():
        k.add("c")
        if len(b.checkers()) > 1:
            k.add("d")
        if move and move.promotion:
            k.add("p")
        if any(b.is_en_passant(m) for m in b.legal_moves):
            k.add("e")
    if move and was_castling != b.castling_rights:
        k.add("r")
    if len(b.piece_map()) <= 6:
        k.add("n")
    if chess.square_file(king) in (0, 7) or chess.square_rank(king) in (0, 7):
        if b.is_check() or king in (chess.A1, chess.H1, chess.A8, chess.H8):
            k.add("k")
    if any(b.is_pinned(b.turn, s) for s in chess.SquareSet(b.occupied_co[b.turn])):
        k.add("i")
    return k


def collect(b, moves, found):
    for m in moves:
        was = b.castling_rights
        b.push(m)
        for k in kinds(b, m, was):
            found[k].append(b.fen(en_passant="fen"))


def lone(rng):
    """Kings and pawns, one king alone (kind l; c/net.c bare_pawns()); one in four has one man more, from which a capture leads there."""
    while True:
        b, side = chess.Board(None), rng.random() < 0.5
        s = rng.sample(chess.SQUARES, 3)
        b.set_piece_at(s[0], chess.Piece(chess.KING, True))
        b.set_piece_at(s[1], chess.Piece(chess.KING, False))
        if rng.randrange(4) == 0:
            b.set_piece_at(s[2], chess.Piece(rng.choice((chess.KNIGHT, chess.BISHOP, chess.ROOK, chess.QUEEN)), rng.random() < 0.5))
        for p in rng.sample([x for x in chess.SQUARES if 0 < chess.square_rank(x) < 7 and not b.piece_at(x)], rng.randrange(1, 9)):
            b.set_piece_at(p, chess.Piece(chess.PAWN, side))
        b.turn = rng.random() < 0.5
        if b.is_valid():
            return b.fen()


def random_game(rng, found, plies=160):
    """Moves at random, but checks, promotions and en passant are liked: rare things come up."""
    b = chess.Board()
    if rng.random() < 0.5:                  # few men: more kings on the edge, more promotions
        b = chess.Board(None)
        men = [chess.KING] + rng.choices([chess.PAWN, chess.PAWN, chess.KNIGHT, chess.BISHOP, chess.ROOK, chess.QUEEN], k=rng.randint(1, 5))
        while True:
            b.clear()
            for c in (True, False):
                for t in men if c else [chess.KING] + rng.choices(men[1:], k=rng.randint(1, len(men) - 1)):
                    s = rng.choice([x for x in chess.SQUARES if not b.piece_at(x) and (t != chess.PAWN or 0 < x >> 3 < 7)])
                    b.set_piece_at(s, chess.Piece(t, c))
            b.turn = rng.random() < 0.5
            if b.is_valid():
                break
    for _ in range(plies):
        l = list(b.legal_moves)
        if not l or b.is_insufficient_material():
            break
        liked = [m for m in l if m.promotion or b.is_en_passant(m) or b.gives_check(m)]
        m = rng.choice(liked) if liked and rng.random() < 0.5 else rng.choice(l)
        collect(b, [m], found)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--lines", required=True)
    ap.add_argument("--games", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--seeds", default="1")
    ap.add_argument("--searches", type=int, default=2400, help="about so many a part")
    ap.add_argument("--nodes", type=int, default=600)
    ap.add_argument("--reported", action="store_true")
    ap.add_argument("--kinds", help="positions of these kinds alone, no games: the letters of integrity.py")
    ap.add_argument("--wide", action="store_true", help="node limits from 32 to 8,000, as many small ones as large ones")
    ap.add_argument("--pool", help="a file of positions by kind for all parts, so that the rare kinds are many different ones")
    ap.add_argument("--make-pool", type=int, metavar="GAMES", help="write the pool from so many recorded games and as many random ones")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    lines = [l.split("\t")[0].split() for l in open(a.lines) if l.strip()]
    with open(a.games) as f:
        rows = f.readlines()
    pool = {k: [] for k in WANTED}
    if a.make_pool:
        rng = random.Random(20261226)
        for r in rng.sample(rows, a.make_pool):
            b = chess.Board()
            collect(b, [chess.Move.from_uci(u) for u in json.loads(r)["moves"]], pool)
        for _ in range(a.make_pool):
            random_game(rng, pool)
        pool = {k: sorted(set(v)) for k, v in pool.items()}
        pool = {k: rng.sample(v, min(len(v), 4000)) for k, v in pool.items()}
        with open(a.pool, "w") as f:
            json.dump(pool, f)
        print(a.pool, " ".join("%s %d" % (k, len(v)) for k, v in pool.items()))
        return
    if a.pool:
        with open(a.pool) as f:
            pool = json.load(f)
    lo, _, hi = a.seeds.partition("-")
    for seed in range(int(lo), int(hi or lo) + 1):
        rng = random.Random(seed)
        out, count = [], 0

        def limit():
            if a.wide:                          # every size alike, from the first look at the clock on: many stops in the first root move
                return int(32 * 250 ** rng.random())
            return rng.choice((64, 200, 500, a.nodes, 2 * a.nodes, 4 * a.nodes)) + rng.randrange(64)

        def position(k, fen, how="C"):
            b = chess.Board(fen)
            out.extend(["%s %s %s" % (how, k, fen), "n %d" % b.legal_moves.count(), "s %d" % limit()])

        if a.reported:
            b = chess.Board(REPORTED)
            for how in "TCCCCCCC":
                position("x", REPORTED, how)
            for k in (50, 100, 300, 1000, 3000, 6000):
                out.extend(["T x " + REPORTED, "s %d" % k])
            for s in (chess.C1, chess.C2, chess.C3, chess.C4, chess.C5, chess.C6, chess.C7, chess.A8, chess.B8, chess.D8, chess.E8, chess.H8):
                c = b.copy()                # White's rook came to c8 from here; the game goes on from there
                c.turn = True
                c.remove_piece_at(chess.C8)
                c.set_piece_at(s, chess.Piece(chess.ROOK, True))
                if c.is_valid():
                    for k in (500, 2000, 6000):
                        out.extend(["T x " + c.fen(), "s %d" % k, "m " + chess.square_name(s) + "c8", "s %d" % k, "b", "a %d 30 %d" % (k, k)])
                        count += 32
        found = {k: [] for k in WANTED}
        third = 0 if a.kinds else a.searches // 3
        n = 0
        while n < third:                        # recorded games, whole, the tables carried along
            moves = json.loads(rng.choice(rows))["moves"]
            out.append("T g " + chess.STARTING_FEN)
            b = chess.Board()
            skip = rng.randrange(3)
            for i, u in enumerate(moves):
                if i % 3 == skip or b.is_check():
                    out.append("s %d" % limit())
                    n += 1
                out.append("m " + u)
                collect(b, [chess.Move.from_uci(u)], found)
        n = 0
        while n < third:                        # the engine's own games
            line = rng.choice(lines)
            out.append("T a " + chess.STARTING_FEN)
            out.extend("m " + u for u in line)
            plies = rng.choice((40, 80, 160))
            out.append("a %d %d %d" % ((limit() if a.wide else rng.choice((150, 400, a.nodes, 2 * a.nodes))), plies, rng.randrange(1 << 30)))
            n += plies * 3 // 4
        for _ in range(30):
            random_game(rng, found)
        order = [k for k in WANTED for _ in range(max(1, third // len(WANTED)))]
        if a.kinds:
            order = [k for k in a.kinds for _ in range(a.searches // len(a.kinds))]
        if not a.kinds or "l" in a.kinds:
            order += ["l"] * max(1, third // len(WANTED))
        rng.shuffle(order)
        for i, k in enumerate(order):
            of = [lone(rng)] if k == "l" else pool.get(k) or found.get(k)
            if of:
                position(k, rng.choice(of), "T" if i % 40 == 0 else "C")
        path = os.path.join(a.out, "part-%04d.txt" % seed)
        with open(path, "w") as f:
            f.write("\n".join(out) + "\n")
        print(path, len(out), "lines;", " ".join("%s %d" % (k, len(v)) for k, v in found.items()))


if __name__ == "__main__":
    main()
