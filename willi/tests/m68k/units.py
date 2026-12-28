#!/usr/bin/env python3
"""units: whether a null move's cut-off is verified (T_NVU) is decided the same in the 68000's search as in the C (units.c).

  python3 tests/m68k/units.py [--cc m68k-linux-gnu-gcc] [--runner m68k-run] [--out DIR] [--show]

The program is built in C alone and with the routines, and their lines are compared. There must be lines with exactly 5 and exactly 6 units, for
both sides, at depths 7 and 8. Then the runner's profile says how often each branch of the question was passed in search.s: one that was not
seen both taken and left alone is a failure too, for then the comparison says nothing about it. Our own code, MIT licence.
"""
import argparse
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run  # noqa: E402  (the freestanding build)

OPTIONS = ["-DWILLI_FIXED_OPTIONS=.qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1", "-DWILLI_PAWN_ENTRIES=128"]
# the labels between which the question stands
WHERE = re.compile(r"Lse_(verify|nv1|nvc)$")
BRANCH = re.compile(r"b(ne|eq|cc|cs|ls|hi|mi|pl|ge|lt)[swl]?$")


def build(a, name, variant):
    core = run.CORE
    run.CORE = [n for n in core if n != "search"]                   # units.c includes it
    try:
        return run.build(a.cc, a.out, "68000-a500", variant, mains=[os.path.join(HERE, "units.c")], name=name, extra=OPTIONS + ["-I" + HERE])
    finally:
        run.CORE = core


def branches(a, elf, profile):
    """Every conditional branch of the question: label, address, text, passed, taken."""
    count = {}
    with open(profile) as f:
        for line in f:
            w = line.split()
            count[int(w[0], 16)] = int(w[1])
    text = subprocess.run([a.cc.replace("gcc", "objdump"), "-d", "--no-show-raw-insn", elf], capture_output=True, text=True, check=True).stdout
    code, label, fresh = [], "", False
    for line in text.splitlines():
        if line.endswith(">:"):
            label, fresh = line.split("<")[1][:-2], True
            continue
        m = re.match(r"\s*([0-9a-f]+):\s+(\S+)\s*(.*)", line)
        if m:
            code.append((int(m[1], 16), label, fresh, m[2], m[3]))
            fresh = False
    rows = []
    for x, y in zip(code, code[1:]):
        if WHERE.match(x[1]) and BRANCH.match(x[3]):
            n = count.get(x[0], 0)
            jumped = sum(r[4] for r in rows if y[2] and "<%s>" % y[1] in r[2])       # those that came to the next line from elsewhere
            rows.append((x[1], x[0], x[3] + " " + x[4], n, n - count.get(y[0], 0) + jumped))
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", default="m68k-run")
    ap.add_argument("--out", default="build")
    ap.add_argument("--timeout", type=int, default=1200)
    ap.add_argument("--show", action="store_true", help="every branch with its counts")
    a = ap.parse_args()
    got, profile = {}, os.path.join(a.out, "units-profile.txt")
    for variant in ("c", "asm"):
        elf = build(a, "units-" + variant, variant)
        try:
            r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "8"] + (["--profile", profile] if variant == "asm" else []) + [elf],
                               capture_output=True, text=True, timeout=a.timeout)
        except subprocess.TimeoutExpired:
            print("units: %s did not end in %d s" % (variant, a.timeout))
            return 1
        got[variant] = r.stdout.splitlines()
        if r.returncode != 0 or not got[variant] or got[variant][-1] != "E" or any(x[0] == "?" for x in got[variant]):
            sys.stderr.write("units: %s ended early\n" % variant + r.stdout[-400:] + r.stderr)
            return 1
    differ = [(x, y) for x, y in zip(got["c"], got["asm"]) if x != y]
    for x, y in differ[:6]:
        print("units: C   " + x + "\nunits: 68k " + y)
    rows = branches(a, elf, profile)
    blind = [r for r in rows if not r[3] or r[4] in (0, r[3])]
    for r in rows if a.show else blind:
        print("units: %-10s %06x %-28s passed %7d, taken %s%s" % (r[0], r[1], r[2], r[3], r[4], "   ONE WAY ONLY" if r in blind else ""))
    have = {tuple(int(v) for v in re.match(r"U \d+ side (\d) units (\d+) depth (\d+)", x).groups()) for x in got["c"] if x[0] == "U"}
    border = all((side, n, d) in have for side in (0, 1) for n in (5, 6) for d in (7, 8))
    print("units: %d nodes searched, %d of them differ; 5 and 6 units for both sides at depths 7 and 8: %s; %d branches of the question, %d not seen both ways"
          % (len(got["c"]) - 1, len(differ), "yes" if border else "NO", len(rows), len(blind)))
    return 1 if differ or blind or not border or len(rows) != 5 or len(got["c"]) != len(got["asm"]) else 0


if __name__ == "__main__":
    sys.exit(main())
