#!/usr/bin/env python3
"""early_men.py: does an evaluation know the worth of men won early? A check for a new network before its first match.

  early_men.py --positions DIR [--name NAME] [--uci 'ENGINE'] [--opt Name=value ...] [--nodes 300,1000,...] -- COMMAND [ARGS...]

COMMAND reads one FEN a line and prints one line for each: the evaluation it plays with, WITHOUT search, from White's view, in whole centipawns of its own scale;
"-" where it gives none. --uci adds the named case: ENGINE is searched with the options given, "go nodes N" at each level.

Why. A network learns the worth of a man from uneven positions, and those are rare while the men stand at home. The ZX Spectrum's network gave a rook 502 in played
games and 310 at home, and its engine left a queen unmade.

DIR holds three files that no training may use:
  games.txt   one FEN a line from played games
  probe.txt   LINE<TAB>KIND<TAB>PLACE<TAB>FEN: opening positions, each first whole (KIND "base"), then with one man taken away (KIND pawn, knight, bishop, rook or queen;
              PLACE home-w, home-b, moved-w or moved-b: whether the man had moved, and whose it was)
  early.txt   GROUP<TAB>SCORE<TAB>FEN: early positions with a man more on one side, and a strong engine's score from White's view

THE BAR, against the network's own values, so that no scale enters:
  1  knight, bishop, rook, queen at home in probe.txt: the median at least 90 % of the median of all such men in played games (games.txt)
  2  the same men: the lowest tenth at least 70 % of that median
  3  the named case and its mirror (--uci): the promotion that takes the knight is played at every level
Reported only: the pawn; men that have moved; early.txt, where the evaluation has the wrong side ahead (both beyond 50 centipawns).
A pass says nothing about strength. A network that fails is not played before the reason is known.
Exit status 0: passed. 1: not passed. 3: 1 and 2 passed, 3 not tried. Needs python-chess.

SPDX-License-Identifier: MIT"""
import argparse
import shlex
import statistics as st
import subprocess
import sys

import chess

N = {1: "pawn", 2: "knight", 3: "bishop", 4: "rook", 5: "queen"}
NEAR = 250          # only from boards the network itself calls near level: far from it every forecast is flat
CASES = (("rnbqkbnr/P1ppppp1/8/7p/8/8/1PPPPPPP/RNBQKBNR w KQkq - 0 5", "a7b8q"), ("rnbqkbnr/1ppppppp/8/8/7P/8/p1PPPPP1/RNBQKBNR b KQkq - 0 5", "a2b1q"))
a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
a.add_argument("--positions", required=True); a.add_argument("--name", default="?"); a.add_argument("--uci"); a.add_argument("--opt", action="append", default=[]); a.add_argument("--nodes", default="300,1000,3000,10000,20000"); a.add_argument("command", nargs="+"); a = a.parse_args(); H = a.positions


def values(fens):
    r = subprocess.run(a.command, input="".join(f + "\n" for f in fens), capture_output=True, text=True)
    v = r.stdout.split()
    if r.returncode or len(v) != len(fens):
        sys.exit("the command gave %d values for %d positions (status %d) %s" % (len(v), len(fens), r.returncode, r.stderr[-300:]))
    return [None if x == "-" else int(float(x)) for x in v]


def tenth(x):
    return sorted(x)[len(x) // 10]


bad, G = [], {}
B = [chess.Board(l.strip()) for l in open(H + "/games.txt")]
J = []
for b, v in zip(B, values([b.fen() for b in B])):
    if v is None or abs(v) > NEAR: continue
    for s, m in b.piece_map().items():
        if m.piece_type != chess.KING:
            c = b.copy(stack=False); c.remove_piece_at(s)
            if c.is_valid(): J.append((m, v, c.fen()))           # a man that shielded a king stays out
for (m, v, _), w in zip(J, values([j[2] for j in J])):
    if w is not None: G.setdefault(N[m.piece_type], []).append(v - w if m.color else w - v)
L = [l.rstrip("\n").split("\t") for l in open(H + "/probe.txt")]; V = values([l[3] for l in L]); base = {l[0]: v for l, v in zip(L, V) if l[1] == "base"}; P = {}
for l, v in zip(L, V):
    if l[1] != "base" and v is not None and base[l[0]] is not None and abs(base[l[0]]) <= NEAR:
        P.setdefault((l[1], l[2][:-2]), []).append((base[l[0]] - v) * (1 if l[2].endswith("-w") else -1))     # w: a man of White's is gone
print("%s\n%-8s%10s%22s%26s" % (a.name, "", "in games", "early, at home", "early, moved"))
for t in N.values():
    g = st.median(G[t]); s = "%-8s%6.0f    " % (t, g)
    for k in ("home", "moved"):
        x = P.get((t, k)); s += "%6s  (lowest tenth %s)" % (("%.0f" % st.median(x), "%.0f" % tenth(x)) if x else ("-", "-"))
        if x and k == "home":
            q, u = st.median(x) / g, tenth(x) / g; s += " %3.0f %%, %3.0f %%" % (100 * q, 100 * u)
            if g <= 0 or q < .9 or u < .7: bad.append(t)
    print(s)
R = [l.rstrip("\n").split("\t") for l in open(H + "/early.txt")]; W = values([r[2] for r in R]); wrong = {}
for r, w in zip(R, W):
    if w is not None: k = wrong.setdefault(r[0], [0, 0]); k[1] += 1; k[0] += w * int(r[1]) < 0 and abs(w) > 50 and abs(int(r[1])) > 50
print("wrong side ahead in early.txt (reported only): " + ", ".join("%s %d of %d" % (k, *v) for k, v in sorted(wrong.items())))
print("1, 2 men at home: " + ("NOT PASSED: " + ", ".join(bad) if bad else "passed"))
if a.uci:
    miss = []
    for f, best in CASES:
        for n in a.nodes.split(","):
            i = "uci\n" + "".join("setoption name %s value %s\n" % tuple(o.split("=", 1)) for o in a.opt) + "isready\nucinewgame\nposition fen %s\ngo nodes %s\n" % (f, n)
            p = subprocess.Popen(shlex.split(a.uci), stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True); p.stdin.write(i); p.stdin.flush(); m = "none"
            for l in p.stdout:
                if l.startswith("bestmove"): m = l.split()[1]; break
            p.stdin.write("quit\n"); p.stdin.close(); p.wait()
            if m != best: miss.append("%s nodes, %s: %s" % (n, "White" if best[0:2] == "a7" else "Black", m))
    print("3 named case: " + ("NOT PASSED: " + "; ".join(miss) if miss else "passed at " + a.nodes)); bad += miss
print("EARLY MEN: " + ("NOT PASSED" if bad else "PASSED" if a.uci else "PASSED as far as tried (the named case needs --uci)"))
sys.exit(1 if bad else 0 if a.uci else 3)
