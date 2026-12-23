#!/usr/bin/env python3
"""test_uci: Karl in a UCI dialogue, against the program it starts from.

  python3 test_uci.py PROGRAM NAME REFERENCE REFERENCE_NAME

Both programs get the same lines through a pipe. Their answers must agree line for line, apart from the
name, times and the process number: the same options, iterations, scores, nodes and moves. The positions have castling, en passant,
promotion, mate, stalemate and a long game behind them. PROGRAM must also
  - give NAME as its name, as REFERENCE gives REFERENCE_NAME;
  - take lines that end in CR LF, as Windows programs send them;
  - keep a time limit;
  - end with status 0 on "quit" and when its input closes.

Our own code, MIT licence.
"""
import re
import subprocess
import sys
import time

SHUFFLE = " ".join(["g1f3 g8f6 f3g1 f6g8"] * 60)      # 240 half-moves
DIALOGUE = [
    "uci",
    "isready",
    "position startpos",
    "go depth 8",
    "position startpos moves e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1",         # White has castled
    "state",
    "go depth 8",
    "position startpos moves e2e4 a7a6 e4e5 d7d5",                                   # exd6 en passant is legal
    "state",
    "go nodes 20000",
    "ucinewgame",
    "position fen 8/P1k5/8/8/8/8/6K1/8 w - - 0 1",                                   # must promote now
    "go depth 9",
    "position fen 7k/5Q2/6K1/8/8/8/8/8 w - - 0 1",                                   # mates next move
    "go depth 6",
    "position fen 7k/5Q2/6K1/8/8/8/8/8 b - - 0 1",                                   # is stalemated
    "state",
    "go depth 6",
    "position startpos moves " + SHUFFLE,
    "state",
    "go depth 6",
    "setoption name HashKB value 64",
    "setoption name Profile value light",
    "position fen r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "go depth 7",
]


def talk(program, lines, end="\n"):
    """The answers to the lines, without what may differ between two runs."""
    r = subprocess.run([program], input="".join(l + end for l in lines), capture_output=True, text=True, timeout=300)
    if r.returncode:
        raise SystemExit("FAIL %s: exit status %d\n%s" % (program, r.returncode, r.stderr))
    out = [l for l in r.stdout.splitlines() if not l.startswith("info string pid")]
    return [re.sub(r" (time|nps) \d+", "", l) for l in out]


def main():
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    program, name, reference, reference_name = sys.argv[1:]
    fails = 0

    def report(ok, what):
        nonlocal fails
        print("%s %s" % ("PASS" if ok else "FAIL", what))
        fails += not ok

    want = talk(reference, DIALOGUE + ["quit"])
    got = talk(program, DIALOGUE + ["quit"])
    names = (got.pop(0), want.pop(0))
    report(names == ("id name " + name, "id name " + reference_name), "the names: %s, %s" % names)
    for w, g in zip(want, got):
        if w != g:
            print("  want %s\n  got  %s" % (w, g))
            break
    report(got == want, "the dialogue: %d lines, %d searches" % (len(want), sum(l.startswith("bestmove") for l in want)))
    moves = [l.split()[1] for l in got if l.startswith("bestmove")]
    report(len(moves) == sum(l.startswith("go") for l in DIALOGUE) and moves[3] == "a7a8q" and moves[5] == "0000",
           "a move for every search: %s" % " ".join(moves))
    report(talk(program, DIALOGUE + ["quit"], "\r\n")[1:] == want, "lines that end in CR LF")
    report(talk(program, DIALOGUE)[1:] == want, "the end of the input ends the program")

    began = time.monotonic()
    timed = talk(program, ["position startpos", "go movetime 1000", "quit"])
    took = time.monotonic() - began
    report(timed[-1].startswith("bestmove ") and 0.4 < took < 2.0, "one second for a move: %.2f s" % took)

    print("%s: the UCI dialogue, %s" % (program, "all checks pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
