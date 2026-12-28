#!/usr/bin/env python3
"""stop: the 68000's search broken off at many node counts (stop.c).

Builds stop.c twice as the A500 program's engine is built (its options constants, the assembly routines alone): with the search
of m68k/68000-late/search.s, and with search.c's own on the same routines. Runs both on the exact 68000, each split over
two processes, and compares them line by line: the same nodes, moves, scores and the same history, countermoves, killers and
transposition table after every stop. What each build finds wrong by itself (a board that is not back, sums that a count from
scratch does not give, a move that is not legal) it prints, and that fails the test as well.

  python3 tests/m68k/stop.py --cc m68k-linux-gnu-gcc --runner PATH --out DIR [--fault NAME | --faults]

--fault NAME plants a fault in a copy of the routines and expects the test to fail; --faults does so with each one of FAULTS.

Our own code, MIT licence.
"""
import argparse
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import run  # noqa: E402

OPTIONS = ["-DWILLI_FIXED_OPTIONS=.qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1", "-DWILLI_PAWN_ENTRIES=128"]
# name: file, text, text with the fault
FAULTS = {
    "unmake": ("search.s", "Lse_undo:\n\tmovl d0,-(a7)\n", "Lse_undo:\n\ttstl _stop\n\tjne Lse_ret0\n\tmovl d0,-(a7)\n"),
    "null": ("search.s", "Lse_n3:\n", "Lse_n3:\n\ttstl _stop\n\tjne Lse_ret0\n"),
    "quiescence": ("qsearchtt.s", "\tnegl d0\n\tmovl d0,-(a7)\n\tjbsr _unmake_move_68k_r\n",
                   "\ttstl _stop\n\tjne Lqs_ret0\n\tnegl d0\n\tmovl d0,-(a7)\n\tjbsr _unmake_move_68k_r\n"),
    "ring-end": ("net.s", "\tjne Lnt_take\n\taddqw #1,d6\n\tmovl d6,d0\n\tandw #63,d0\n\tlslw #8,d0\n\tlea _net_ring+8,a3\n\taddl d0,a3\n",
                 "\tjne Lnt_take\n\taddqw #1,d6\n\tmovl d6,d0\n\tandw #63,d0\n\tlslw #8,d0\n\tlea _net_ring+8,a3\n\taddl d0,a3\n"
                 "\tcmpl #_net_ring+8+63*256,a3\n\tjne Lnt_test\n\taddqw #1,(a6)\nLnt_test:\n"),     # the sums below the ring's last place: part 7
    "goes-on": ("search.s", "\ttstl _stop\n\tjne Lse_halt\n", ""),       # the stop is not seen after a move: values of 0 are kept
}


def place():
    """The network's shape: the bytes of a place in the ring, and of its sums."""
    h = int(re.search(r"#define NET_H (\d+)", open(os.path.join(run.WILLI, "c", "net_weights.h")).read()).group(1))
    return {16: 64, 32: 128}.get(h, 256), 2 * h


def build(a, name, extra, variant="asm"):
    bytes_, sums = place()
    core = run.CORE
    run.CORE = [n for n in core if n != "search"]                   # stop.c includes it
    try:
        return run.build(a.cc, a.out, "68000-a500", variant, mains=[os.path.join(run.HERE, "stop.c")], name=name,
                         extra=OPTIONS + ["-I" + run.HERE, "-DSTOP_PLACE=%d" % bytes_, "-DSTOP_SUMS=%d" % sums,
                                          "-DSTOP_COUNTS=%d" % a.counts] + extra)
    finally:
        run.CORE = core


def lines(a, elf):
    """The output of both parts, and what went wrong in the running."""
    out, wrong = [], []
    procs = [subprocess.Popen([a.runner, "--cpu", "68000", "--ram", "4", elf, str(p), "2"], stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, text=True) for p in (0, 1)]
    for p, q in enumerate(procs):
        try:
            text, err = q.communicate(timeout=a.timeout)
        except subprocess.TimeoutExpired:
            q.kill()
            text, err = q.communicate()
            wrong.append("part %d did not end in %d s" % (p, a.timeout))
        rows = text.splitlines()
        if not rows or not rows[-1].startswith("E "):
            wrong.append("part %d stopped after %d lines: %s" % (p, len(rows), (err.strip().splitlines() or ["?"])[0]))
        out.append(rows)
    return out, wrong


def judge(name, got, want, wrong):
    faults = [r for part in got for r in part if r.startswith("F ")]
    tests = [r for part in got for r in part if r.startswith("S ")]
    different = 0
    for g, w in zip(got, want):
        g, w = ([r for r in x if r.startswith("S ")] for x in (g, w))
        for x, y in zip(g, w):
            if x != y:
                different += 1
                if different <= 3:
                    wrong.append("differs from the search in C:\n    68k %s\n    C   %s" % (x, y))
        if len(g) != len(w):
            wrong.append("%d tests, the search in C has %d" % (len(g), len(w)))
    nodes = sum(int(r.split()[5]) for r in tests)
    ok = not faults and not different and not wrong
    print("stop %s: %d stopped searches, %d nodes, %d faults, %d differ from the search in C: %s"
          % (name, len(tests), nodes, len(faults), different, "ok" if ok else "FAILED"))
    p = [r.split() for part in got for r in part if r.startswith("P ")]
    q = [r for r in tests if r.split()[2] == "q"]
    print("  a root move proven better was in its second search at %d of the stops (%d of the %d made for it); another move was played after %d of them"
          % (sum(int(x[1]) for x in p), sum(not r.endswith("proven 0") for r in q), len(q), sum(int(x[8]) for x in p)))
    for what, first in (("mates", 5), ("draws", 6)):
        c = [r for r in q if int(r.split()[1]) // 1000 == first]
        print("  ... where that search ends in %s: %d of %d" % (what, sum(not r.endswith("proven 0") for r in c), len(c)))
    for r in faults[:4] + wrong[:4]:
        print("  " + r)
    return ok


def with_fault(a, name):
    file, text, bad = FAULTS[name]
    real = run.routine_files

    def files(which, flags):
        r = real(which, flags)
        for i, f in enumerate(r):
            if os.path.basename(f) == file:
                s = open(f).read()
                if s.count(text) != 1:
                    raise SystemExit("stop.py: the place of the fault %s is not in %s" % (name, f))
                d = os.path.join(a.out, "fault-" + name)
                os.makedirs(d, exist_ok=True)
                r[i] = os.path.join(d, file)
                with open(r[i], "w") as w:
                    w.write(s.replace(text, bad))
        return r
    run.routine_files = files
    try:
        return build(a, "stop-" + name, [])
    finally:
        run.routine_files = real


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--counts", type=int, default=12, help="node counts for each position")
    ap.add_argument("--late", action="store_true", help="part 7 alone, late in a game, beside a program in C alone; without it the search in C uses the same routines")
    ap.add_argument("--timeout", type=int, default=240)
    ap.add_argument("--fault", choices=sorted(FAULTS))
    ap.add_argument("--faults", action="store_true")
    a = ap.parse_args()
    if a.late:
        OPTIONS.append("-DSTOP_LATE")
    os.makedirs(a.out, exist_ok=True)
    want, wrong = lines(a, build(a, "stop-c", [], "c") if a.late else build(a, "stop-c", ["-DSTOP_C_SEARCH"]))
    good = judge("search in C", want, want, wrong)
    if a.fault or a.faults:
        for name in [a.fault] if a.fault else FAULTS:
            red = not judge("with the fault " + name, *(lambda r: (r[0], want, r[1]))(lines(a, with_fault(a, name))))
            print("the fault %s: %s" % (name, "found" if red else "NOT FOUND"))
            good &= red
    else:
        good &= judge("search.s", *(lambda r: (r[0], want, r[1]))(lines(a, build(a, "stop-68k", []))))
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
