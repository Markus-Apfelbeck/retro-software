#!/usr/bin/env python3
"""rare: searches from positions that no game brings, the A500 program's engine in C beside its assembly routines on the 68000 model (rare.c).

  python3 tests/m68k/rare.py [--cc m68k-linux-gnu-gcc] [--runner m68k-run] [--out DIR] [--depth 4]

Our own code, MIT licence.
"""
import argparse
import os
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run  # noqa: E402  (the freestanding build)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", default="m68k-run")
    ap.add_argument("--out", default="build")
    ap.add_argument("--depth", default="4")
    ap.add_argument("--timeout", type=int, default=1200)
    a = ap.parse_args()
    got = {}
    for variant in ("c", "asm"):
        elf = run.build(a.cc, a.out, "68000-a500-fixed", variant, mains=[os.path.join(HERE, "rare.c")], name="rare-" + variant)
        try:
            r = subprocess.run([a.runner, "--cpu", "68000", elf, a.depth], capture_output=True, text=True, timeout=a.timeout)
        except subprocess.TimeoutExpired:
            print("rare: %s did not end in %d s" % (variant, a.timeout))
            return 1
        got[variant] = r.stdout.splitlines()
        if r.returncode != 0:
            sys.stderr.write(r.stdout[-400:] + r.stderr)
            return 1
    differ = [(x, y) for x, y in zip(got["c"], got["asm"]) if x != y or "another" in x]
    for x, y in differ:
        print("rare: C   " + x + "\nrare: 68k " + y)
    if differ or len(got["c"]) != len(got["asm"]) or not got["c"]:
        print("rare: %d of %d searches differ" % (len(differ), len(got["c"])))
        return 1
    late = sum(" half moves: " in x for x in got["c"])
    if late < 24:
        print("rare: only %d searches late in a game" % late)
        return 1
    print("rare: %d positions that no game brings, each on empty and on used tables, and %d late in a game, to depth %s: the routines search as the C"
          % ((len(got["c"]) - late) // 2, late, a.depth))
    return 0


if __name__ == "__main__":
    sys.exit(main())
