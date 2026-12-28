#!/usr/bin/env python3
"""integrity_rare.py GAMES.jsonl POOL.json: double checks and checks that en passant answers, met in recorded games and made up, into
the pool of integrity_games.py (--make-pool writes it first; python-chess, on the host only). Our own code, MIT licence."""
import json, random, sys, chess
games, path = sys.argv[1:3]; rng = random.Random(7); pool = json.load(open(path)); d, e = set(pool["d"]), set(pool["e"]); near = 0
def look(b):
    if b.is_check():
        if len(b.checkers()) > 1: d.add(b.fen(en_passant="fen"))
        if b.ep_square is not None and any(b.is_en_passant(m) for m in b.legal_moves): e.add(b.fen(en_passant="fen"))
for r in rng.sample(open(games).readlines(), 1500):
    b = chess.Board()
    for u in json.loads(r)["moves"]: b.push(chess.Move.from_uci(u)); look(b)
n = 0
while (len(e) < 150 or len(d) < 400) and n < 400000:        # made: a king and an enemy pawn's double step beside one of ours, other men at random
    n += 1; b = chess.Board(None); w = rng.random() < 0.5; f = rng.randrange(8); g = f + rng.choice((-1, 1)); k = f + rng.choice((-1, 1))
    if not (0 <= g < 8 and 0 <= k < 8): continue
    r5, rk, r7 = (4, 5 - 2, 6) if w else (3, 4, 1)              # w: White to answer d7-d5+: pawn d5, king on the fourth, our pawn beside it
    b.set_piece_at(chess.square(f, r7), chess.Piece(chess.PAWN, not w)); b.set_piece_at(chess.square(k, rk), chess.Piece(chess.KING, w))
    b.set_piece_at(chess.square(g, r5), chess.Piece(chess.PAWN, w))
    for t, c in [(chess.KING, not w)] + [(rng.choice((chess.KNIGHT, chess.BISHOP, chess.ROOK, chess.QUEEN)), rng.random() < 0.5) for _ in range(rng.randrange(7))]:
        s = rng.choice([x for x in chess.SQUARES if not b.piece_at(x)]); b.set_piece_at(s, chess.Piece(t, c))
    b.turn = not w
    if not b.is_valid(): continue
    for m in b.legal_moves:
        b.push(m); look(b); b.pop()
pool["d"], pool["e"] = sorted(d)[:4000], sorted(e)[:4000]; json.dump(pool, open(path, "w")); print({k: len(v) for k, v in pool.items()}, "made", n)
