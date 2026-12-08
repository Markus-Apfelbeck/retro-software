"""Perft of the 5100 BASIC chess program in the host interpreter, against python-chess."""
import sys, time, subprocess, re
sys.path.insert(0, __import__('os').path.dirname(__file__))
import chess
from fen2setup import setup
from bas5100 import Program, Halt
POS = [("start", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"),
       ("kiwipete", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"),
       ("position 3", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1"),
       ("position 4", "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1"),
       ("position 5", "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8"),
       ("position 6", "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10"),
       ("ep black", "8/8/8/8/k2Pp2Q/8/8/3K4 b - d3 0 1")]
def pc(b, d):
    if d == 0: return 1
    n = 0
    for m in b.legal_moves: b.push(m); n += pc(b, d-1); b.pop()
    return n
src = open(sys.argv[1]).read()
maxd = int(sys.argv[2]) if len(sys.argv) > 2 else 3
ok = True
for name, fen in POS:
    for d in range(1, maxd + 1):
        inputs = ['6'] + setup(fen) + ['7', str(d), '9']
        p = Program(src, inputs)
        t = time.time()
        try:
            p.run(10**10)
        except Halt as h:
            pass
        got = [l for l in p.out if 'PERFT' in l and '=' in l]
        n = int(re.findall(r'=\s*(\d+)', got[-1])[0]) if got else -1
        e = pc(chess.Board(fen), d)
        ok &= n == e
        print(f"{name:11} d{d} expected {e:>6} got {n:>6} {'ok' if n == e else 'MISMATCH'} ({p.count} statements, {time.time()-t:.1f} s host)", flush=True)
print("ALL OK" if ok else "FAILURES")
