#!/bin/sh
# run.sh: the tests of CalcSim Chess C64 that need no emulator, and the record of those that do.
#   sh tests/run.sh            (from anywhere; Python 3 only)
#
# Without an emulator:
#  1. perft: tests/perft.py, an independent perft in Python, reproduces every expected leaf count of
#     positions/perft.txt (the 6510 engine reproduces the same counts in the harness, item 3).
#  2. the expected results: every move in expected/*.txt is legal in its position (checked with perft.py's move
#     generator), every position of expected/ is one of positions/, and the node totals add up.
# With the project's test harness (a 6510 on 64 KB of flat RAM that calls the engine's routines by symbol; it lives
# in the project's development tree and is not part of this repository), on build/chess64-core.prg:
#  3. perft on the engine: positions/perft.txt, all 24 counts;
#  4. the node-identity bench: positions/bench.txt at depth 4, the clock frozen, the book off; move, score and node
#     count of each position equal to expected/bench-d4.txt (83,034 nodes; fingerprint 7ee4df78ca627a4f);
#  5. the mate sets: positions/mates.txt at depths 4 and 5, equal to expected/mates-d4.txt and mates-d5.txt;
#  6. the tactical set: positions/tactical.txt at 15 s of machine time a move, equal to expected/tactical-15s.txt;
#  7. the conversion suite: positions/conversion.epd, the winning side played to the end (docs/HISTORY.md has the
#     results by release).
# Any change to the engine that is meant to keep the search (a speed change) must leave items 3 to 6 unchanged.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
echo "1. perft (Python):"
python3 -B perft.py check positions/perft.txt | sed 's/^/   /'
echo "2. the expected results:"
python3 -B - << 'PY'
import os, sys
sys.path.insert(0, '.')
from perft import parse, moves, play, attacked

def legal_uci(fen):
    pos = parse(fen)
    out = set()
    for m in moves(pos):
        q = play(pos, m)
        k = next(s for s, p in q[0].items() if p == ('K' if pos[1] else 'k'))
        if not attacked(q[0], k, q[1]):
            sq = lambda s: 'abcdefgh'[s & 7] + str((s >> 4) + 1)
            out.add(sq(m[0]) + sq(m[1]))
    return out

def table(path):
    return [l.rstrip('\n').split('|') for l in open(path) if l.strip() and not l.startswith('#')]

fens = {}
for f in ('bench', 'mates', 'tactical'):
    for r in table(f'positions/{f}.txt'):
        fens[r[0]] = r[1]
bad = 0
for f, src in (('bench-d4', 'bench'), ('mates-d4', 'mates'), ('mates-d5', 'mates'), ('tactical-15s', 'tactical')):
    rows = table(f'expected/{f}.txt')
    names = [r[0] for r in table(f'positions/{src}.txt')]
    if [r[0] for r in rows] != names:
        print(f'   expected/{f}.txt: the positions differ from positions/{src}.txt'); bad += 1
    for r in rows:
        if r[1] not in legal_uci(fens[r[0]]):
            print(f'   expected/{f}.txt: {r[0]}: {r[1]} is not a legal move'); bad += 1
    total = [l for l in open(f'expected/{f}.txt') if l.startswith('# total')]
    nodes = sum(int(r[4] if f == 'tactical-15s' else r[3]) for r in rows)
    if total and int(total[0].split()[2]) != nodes:
        print(f'   expected/{f}.txt: the total is not the sum of the nodes'); bad += 1
    print(f'   expected/{f}.txt: {len(rows)} positions, every move legal, {nodes:,} nodes')
sys.exit(1 if bad else 0)
PY
echo "3-7 need the project's test harness (see the head of this file and tests/README.md)."
