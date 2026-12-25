#!/usr/bin/env python3
"""qtrace.py C-BUILD ASM-BUILD: is every node of the quiescence search the same in the C and in p6/qsearch.S?

A node changes the counts and the hash table and searches its captures with itself, so the check build cannot run the
assembly beside its C. Two builds with -DKARL_QTRACE therefore do the same work (make ... karl qnodes with
ASM="-DKARL_QTRACE" and with ASM="-DKARL_ASM -DKARL_QTRACE"): each writes down every node when it ends, by position, alpha, beta, ply, check, value,
node count, depth reached, stop, and the table's bucket as the node left it. The records must agree. The first work calls
the node itself with arguments and table entries of every kind (tests/qnodes.c); the searches after it have a table so small that positions push each other out, searches stopped by a limit, several
searches of one game after another, promotions, en passant, mates and positions with almost no pieces.
Our own code, MIT licence.
"""
import os
import struct
import subprocess
import sys
import tempfile

RECORD = struct.Struct("<18I")
NAMES = ["key", "key", "alpha", "beta", "ply", "check", "value", "nodes", "nodes", "depth"] + ["table"] * 8
GAME = "position startpos moves e2e4 a7a6 e4e5 d7d5 e5d6 e7d6 d2d4 g8f6".split(" ")
FENS = [
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "8/PPPk4/8/8/8/8/4Kppp/8 b - - 0 1",                    # promotions, with captures from the next move on
    "n1n5/PPPk4/8/8/8/8/4Kppp/5N1N b - - 0 1",
    "8/8/8/2k5/2pP4/8/B7/4K3 b - d3 0 3",                   # en passant
    "8/8/1k6/8/2pP4/8/5BK1/8 b - d3 0 1",
    "3k4/8/8/8/3p4/8/2P1P3/3K1N1n w - - 0 1",               # few pieces: draws by material inside the captures
    "8/8/4k3/3n4/3P4/4K3/8/5B2 w - - 0 1",
    "8/8/3bk3/8/3p4/2B1K3/8/8 w - - 0 1",                   # ... with a bishop each
    "8/8/8/4k3/2b5/3P4/1K1B4/8 b - - 0 1",
    "8/8/8/8/2n5/1k1p4/8/K1N5 w - - 0 1",
    "7k/7p/5K2/8/8/8/6p1/R7 b - - 0 1",                     # the side to move is mated soon
    "5k2/7p/3K4/8/8/8/p6p/R6R b - - 0 1",
    "kr6/pp6/8/3N4/8/8/Q5PP/6K1 b - - 0 1",
    "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1",                # mates: scores that count from the node
    "r1b2k1r/ppp1bppp/8/1B1Q4/5q2/2P5/PPP2PPP/R3R1K1 w - - 1 1",
    "q2q2k1/5ppp/8/8/8/8/5PPP/Q2Q2K1 w - - 0 1",
    "3Q4/1Q4Q1/4Q3/2Q4R/Q4Q2/3Q4/1Q4Rp/1K1BBNNk b - - 0 1",
]
WORK = [                        # program, arguments, input
    (["qnodes", os.path.join(os.path.dirname(os.path.abspath(__file__)), "perftsuite.epd"), "400"], ""),
    (["karl", "bench", "8"], ""),
    (["karl", "bench", "7", "HashKB=32"], ""),
    (["karl", "benchnodes", "3000"], ""),
    (["karl", "uci"], "".join(" ".join(GAME[:3 + n]) + "\ngo depth 8\n" for n in range(1, len(GAME) - 2)) + "quit\n"),
    (["karl", "uci"], "setoption name HashKB value 64\n"
              + "".join("position fen %s\ngo depth 9\ngo nodes 20000\n" % f for f in FENS) + "quit\n"),
    # the 64th search of a game has the age 0, which an empty entry has too
    (["karl", "uci"], "position startpos\n" + "go depth 1\n" * 63 + "position fen %s\ngo depth 6\nquit\n" % FENS[0]),
]


def compare(c_build, asm_build, folder, args, lines):
    """One work by both builds: the nodes compared and what differs, or None."""
    files, codes = [os.path.join(folder, n) for n in ("c", "asm")], []
    try:
        for build, name in zip((c_build, asm_build), files):
            run = subprocess.run([os.path.join(os.path.abspath(build), args[0])] + args[1:], input=lines, capture_output=True, text=True,
                                 env=dict(os.environ, KARL_QTRACE=name), timeout=600, check=False)
            codes.append(run.returncode)
        if codes != [0, 0]:
            return 0, "exit codes %s" % codes
        nodes = 0
        with open(files[0], "rb") as c, open(files[1], "rb") as asm:
            while True:
                a, b = c.read(RECORD.size * 4096), asm.read(RECORD.size * 4096)
                if a != b:
                    at = 0
                    while a[at:at + RECORD.size] == b[at:at + RECORD.size]:
                        at += RECORD.size
                    a, b, nodes = a[at:at + RECORD.size], b[at:at + RECORD.size], nodes + at // RECORD.size
                    if len(a) != RECORD.size or len(b) != RECORD.size:
                        return nodes, "one of the two ends at node %d" % nodes
                    x, y = RECORD.unpack(a), RECORD.unpack(b)
                    return nodes, "node %d of key %08x%08x: " % (nodes, x[1], x[0]) + ", ".join(
                        "%s %x, the C %x" % (NAMES[i], y[i], x[i]) for i in range(18) if x[i] != y[i])
                if not a:
                    return nodes, None if nodes else "no node"
                nodes += len(a) // RECORD.size
    finally:
        for name in files:
            if os.path.exists(name):
                os.remove(name)


def main():
    total, bad = 0, 0
    with tempfile.TemporaryDirectory() as folder:
        for number, (args, lines) in enumerate(WORK, 1):
            nodes, wrong = compare(sys.argv[1], sys.argv[2], folder, args, lines)
            total += nodes
            bad += wrong is not None
            print("%s work %d (%s): %s" % ("BAD" if wrong else "ok ", number, " ".join(os.path.basename(a) for a in args), wrong or "%d nodes" % nodes))
    print("qtrace: %d nodes of the quiescence, %s" % (total, "%d of %d works differ" % (bad, len(WORK)) if bad else "no difference"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
