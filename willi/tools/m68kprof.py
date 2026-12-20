#!/usr/bin/env python3
"""m68kprof: an exact profile from tools/m68k-run (--profile), summed by function.

  python3 tools/m68kprof.py PROFILE PROGRAM.elf NODES [--nm m68k-linux-gnu-nm] [--top N]

PROFILE holds "ADDR COUNT CLOCKS" per executed instruction address; the program's symbols
(`nm -n`) map each address to the function it lies in. Prints each function's clocks, its share
of the run and its clocks a node (NODES: the search's node count, from the bench line), the
largest first; the 68000 and 68010 count their bus cycles exactly, so the figures carry no
sampling error. A leading underscore of the test build's C names is dropped.

Our own code, MIT licence.
"""
import argparse
import bisect
import subprocess


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("profile")
    ap.add_argument("elf")
    ap.add_argument("nodes", type=int)
    ap.add_argument("--nm", default="m68k-linux-gnu-nm")
    ap.add_argument("--top", type=int, default=30)
    a = ap.parse_args()
    syms = []
    for line in subprocess.run([a.nm, "-n", a.elf], capture_output=True, text=True, check=True).stdout.splitlines():
        t = line.split()
        # Labels of the assembly routines (L...) lie inside a routine and belong to it.
        if len(t) == 3 and t[1] in "Tt" and not t[2].startswith("L"):
            syms.append((int(t[0], 16), t[2][1:] if t[2].startswith("_") else t[2]))
    starts = [s[0] for s in syms]
    by_fn, total = {}, 0.0
    for line in open(a.profile):
        addr, count, clocks = line.split()
        i = bisect.bisect_right(starts, int(addr, 16)) - 1
        name = syms[i][1] if i >= 0 else "(below the program)"
        c = float(clocks)
        by_fn[name] = by_fn.get(name, 0.0) + c
        total += c
    print("%-28s %14s %7s %10s" % ("function", "clocks", "share", "clk/node"))
    for name, c in sorted(by_fn.items(), key=lambda x: -x[1])[:a.top]:
        print("%-28s %14.0f %6.1f%% %10.0f" % (name, c, 100 * c / total, c / a.nodes))
    print("%-28s %14.0f %6.1f%% %10.0f" % ("total", total, 100.0, total / a.nodes))


if __name__ == "__main__":
    main()
