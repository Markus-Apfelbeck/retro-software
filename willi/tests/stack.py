#!/usr/bin/env python3
"""stack: the search on a small stack (uci/main.c, set_stack_floor; c/search.c, search_stack_floor).

  python3 tests/stack.py PLAIN FLOOR
      PLAIN   a host build without the floor
      FLOOR   the same with -DWILLI_STACK_FLOOR: the NeXT's code, on the host

On the NeXT (512 KB a process) Willi stopped answering where iterations cost next to nothing and the search ran past
depth 115 (22 Dec 2026). Each position below is searched to the last depth there is, or for a while, under stacks of
512 KB and less:
  - FLOOR must answer every one, with a legal-looking move and exit status 0;
  - PLAIN must fail on the mate position at 512 KB: else the test would prove nothing;
  - with the host's own stack both must give the same line, node for node: the floor changes nothing above it.

Our own code, MIT licence.
"""
import re
import resource
import subprocess
import sys

MATED = "6k1/5p2/6p1/3P3p/4P2P/6PK/1r3q2/8 w - - 0 53"       # White is mated next move
POSITIONS = [
    ("mated next move", MATED, "go depth 120"),
    ("mated next move, by time", MATED, "go movetime 1000"),
    ("mates next move", "7k/5Q2/6K1/8/8/8/8/8 w - - 0 1", "go depth 120"),
    ("a blocked pawn ending", "8/8/4k3/3p4/3P4/4K3/8/8 w - - 0 1", "go movetime 2000"),
    ("king and pawn against king, drawn", "8/8/8/4k3/8/4K3/4P3/8 w - - 0 1", "go movetime 2000"),
    ("the fifty-move rule near", "8/8/4k3/8/8/4K3/4R2r/8 w - - 96 90", "go movetime 2000"),
    ("the start position", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "go depth 10"),
]


def ask(binary, fen, go, kb):
    def limit():
        if kb:
            resource.setrlimit(resource.RLIMIT_STACK, (kb * 1024, kb * 1024))
    p = subprocess.run([binary], input="ucinewgame\nposition fen %s\n%s\n" % (fen, go), capture_output=True, text=True,
                       preexec_fn=limit, timeout=60)
    best = re.findall(r"^bestmove (\S+)", p.stdout, re.M)
    last = re.findall(r"^info depth (\d+) .* nodes (\d+)", p.stdout, re.M)
    return p.returncode, best[0] if best else None, last[-1] if last else None


def main():
    plain, floor = sys.argv[1:3]
    fails = 0

    def report(ok, text):
        nonlocal fails
        print("%s %s" % ("PASS" if ok else "FAIL", text))
        fails += not ok

    rc, best, last = ask(plain, MATED, "go depth 120", 512)
    report(rc != 0 and best is None, "without the floor, 512 KB: no answer (status %d, last depth %s)" % (rc, last and last[0]))
    for kb in (512, 384, 256):
        for name, fen, go in POSITIONS:
            rc, best, last = ask(floor, fen, go, kb)
            report(rc == 0 and best and re.match(r"^[a-h][1-8][a-h][1-8][qrbn]?$", best) is not None,
                   "%d KB, %s, %s: %s, depth %s" % (kb, name, go, best, last and last[0]))
    for name, fen, go in POSITIONS:
        if "depth" in go:
            a, b = ask(plain, fen, go, 0), ask(floor, fen, go, 0)
            report(a == b and a[1], "the host's stack, %s: the same with and without the floor, %s" % (name, b[1:]))
    print("stack: %s" % ("all cases pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
