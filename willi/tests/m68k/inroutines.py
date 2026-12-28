#!/usr/bin/env python3
"""inroutines: the A500 program searches in its 68000 routines, and not in the C that they are written from.

  python3 tests/m68k/inroutines.py --runner M68K_RUN build-amiga/willi-m68k.elf

Both give the same moves and nodes, so no comparison of trees sees the difference; at 15 seconds a move the C has far fewer nodes. The
program runs its bench to two depths with a count of every instruction (m68k-run --profile). What the deeper bench has more is
search, for the start, the tables and the cleared hash table are the same in both. Of that nearly all clocks must be spent in the routines' files, and
the C search must be entered for the root alone.

Our own code, MIT licence."""
import argparse
import bisect
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(1, os.path.join(HERE, "..", "..", "amiga"))
import run      # noqa: E402
import build    # noqa: E402
LEAST = 90.0                    # per cent; 97.1 on 28 December 2026
C_SEARCH = ("_search", "_qsearch", "_qsearch_c", "_qs_tt_c", "_make_move_c", "_unmake_move_c", "_evaluate_c", "_evaluate_net", "_gen_captures_c", "_see_ge_c")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("elf")
    p.add_argument("--runner", required=True)
    p.add_argument("--nm", default="m68k-linux-gnu-nm")
    a = p.parse_args()
    labels = set()
    for path in run.routine_files("68000", build.ENGINE_FLAGS):
        with open(path) as f:
            labels |= set(re.findall(r"^(\w+):", f.read(), re.M))
    names = [l.split() for l in subprocess.run([a.nm, "-n", a.elf], capture_output=True, text=True, check=True).stdout.splitlines()]
    names = [(int(l[0], 16), l[2]) for l in names if len(l) == 3 and l[1] in "tT"]
    # a label stands for what follows it up to the next one; local names of the C (.L...) are left out
    names = [(at, n) for at, n in names if not n.startswith(".L")]
    places = [at for at, _ in names]
    runs = []
    with tempfile.TemporaryDirectory() as d:
        for depth in ("4", "6"):
            r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "1", "--profile", os.path.join(d, "p"), a.elf, "bench", depth], capture_output=True, text=True)
            nodes = re.search(r"nodes (\d+) signature", r.stdout)
            if r.returncode or not nodes:
                print("inroutines: bench %s failed: %s" % (depth, (r.stdout + r.stderr).strip()[-300:]))
                return 1
            clocks, entered = {}, {}
            with open(os.path.join(d, "p")) as f:
                for line in f:
                    at, times, spent = line.split()
                    k = bisect.bisect_right(places, int(at, 16)) - 1
                    if k >= 0:
                        n = names[k][1]
                        clocks[n] = clocks.get(n, 0) + int(spent)
                        if places[k] == int(at, 16):
                            entered[n] = int(times)
            runs.append((int(nodes.group(1)), clocks, entered))
    (n0, c0, e0), (n1, c1, e1) = runs
    more = {n: v - c0.get(n, 0) for n, v in c1.items()}
    share = 100.0 * sum(v for n, v in more.items() if n in labels) / sum(more.values())
    into = lambda e: {n: v for n, v in e.items() if re.sub(r"\.(constprop|isra|part|cold)\.?\d*", "", n) in C_SEARCH}
    c_calls = {n: v - e0.get(n, 0) for n, v in into(e1).items()}
    routine = e1.get("_search_68k", 0) - e0.get("_search_68k", 0)
    rest = sorted(((v, n) for n, v in more.items() if n not in labels), reverse=True)[:6]
    print("inroutines: %d nodes more in bench 6 than in bench 4: %.1f %% of their clocks in the 68000's routines (at least %.0f), search_68k entered %d times from the root, "
          "the C: %s" % (n1 - n0, share, LEAST, routine, ", ".join("%s %d" % x for x in sorted(c_calls.items())) or "never"))
    print("inroutines: the most clocks outside: " + ", ".join("%s %.2f %%" % (n, 100.0 * v / sum(more.values())) for v, n in rest))
    if share < LEAST or routine <= 0 or max(c_calls.values(), default=0) * 20 > n1 - n0:
        print("inroutines: the program searches in C, in part or in whole")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
