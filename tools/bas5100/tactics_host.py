"""Tactical test positions for the 5100 BASIC chess (test build, host interpreter): set up, level, '0' = engine moves."""
import sys, re
sys.path.insert(0, __import__('os').path.dirname(__file__))
from fen2setup import setup
from bas5100 import Program, Halt
TESTS = [
 ("mate in 1 (back rank)", "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1", ["A1-A8"]),
 ("mate in 1 (queen)", "k7/8/2K5/8/8/8/8/1Q6 w - - 0 1", ["B1-B7"]),
 ("win the hanging queen", "rnb1kbnr/pppp1ppp/8/4p3/4q3/2N5/PPPP1PPP/R1BQKBNR w KQkq - 0 1", ["C3-E4"]),
 ("take the free rook", "4k3/8/8/3r4/8/2N5/8/4K3 w - - 0 1", ["C3-D5"]),
 ("save the attacked knight", "4k3/8/8/3n4/4P3/8/8/4K3 b - - 0 1", ["D5-B4", "D5-B6", "D5-C3", "D5-E3", "D5-F4", "D5-F6", "D5-C7", "D5-E7"]),
 ("do not take a defended pawn with the queen", "4k3/8/2p5/3p4/8/8/3Q4/4K3 w - - 0 1", None),
 ("promote", "8/4P1k1/8/8/8/8/8/4K3 w - - 0 1", ["E7-E8"]),
 ("black mates in 1", "r5k1/8/8/8/8/8/5PPP/6K1 b - - 0 1", ["A8-A1"]),
 ("stop the back-rank mate", "r5k1/5ppp/8/8/8/8/5PPP/4R1K1 b - - 0 1", None),
 ("recapture", "4k3/8/8/3p4/4P3/8/8/4K3 b - - 0 1", ["D5-E4"]),
]
src = open(sys.argv[1]).read()
levels = sys.argv[2].split(',') if len(sys.argv) > 2 else ['1', '2']
for lev in levels:
    for name, fen, want in TESTS:
        p = Program(src, ['6'] + setup(fen) + [lev, '0', '9'])
        c0 = None
        try:
            p.run(10**9)
        except Halt:
            pass
        mv = [l for l in p.out if 'I MOVE' in l]
        got = mv[-1].split()[-1] if mv else '?'
        extra = [l for l in p.out if 'CHECK' in l or 'MATE' in l]
        verdict = '' if want is None else ('ok' if got in want else 'MISS')
        print(f"L{lev} {name:44} {got:7} {verdict:4} {extra[-1] if extra else ''} ({p.count} st)", flush=True)
