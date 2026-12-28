#!/usr/bin/env python3
"""integrity_material.py equal_fens.h POOL.json: positions of extreme material (kind m) into the pool of integrity_games.py: those of
FENS.h and what random moves make of them (python-chess, on the host only). Our own code, MIT licence."""
import json, random, re, sys, chess
f, path = sys.argv[1:3]; rng = random.Random(11); pool = json.load(open(path)); m = set()
F = re.findall(r'"(.*)",', open(f).read())
for _ in range(400):
    b = chess.Board(rng.choice(F))
    for _ in range(rng.randrange(14)):
        l = list(b.legal_moves)
        if not l: break
        q = [x for x in l if x.promotion == chess.QUEEN]
        b.push(rng.choice(q) if q and rng.random() < 0.6 else rng.choice(l))
    if any(b.legal_moves): m.add(b.fen(en_passant="fen"))
pool["m"] = sorted(m); json.dump(pool, open(path, "w")); print(len(m), "positions of extreme material")
