#!/usr/bin/env python3
"""constants: every tuned constant of c/tune.h has the same value in all its places.

  python3 tests/constants.py            (build.sh runs it; it reads files and builds nothing)

A constant stands in c/tune.h, and some stand elsewhere as well: in m68k/gen/search000.py (TUNED, from there in m68k/layout.h and in the 68000's
search), in tools/gen_lmr.py (the reductions' table, c/lmr.h), as a number in the quiescence routines. A build compiles with one of them
changed and the others not, and what comes out is a program that will not start, or one that searches with the old value. So each name of tune.h
is in one of the lists below, and a name that is in none is an error: whoever adds it says here where it stands.

Our own code, MIT licence."""
import glob
import importlib.util
import os
import re
import sys

WILLI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# in the C alone: the root, the time, what the 68000's search has only in its present form, tests' builds
C_ONLY = "ASP CORRW RFL PRN RFH GVD GVU SHOW CLK TBN TBL TBE TBC TBD TBS TBK TBH TBF TBX TBM GC GCD GCU GCN GCL GCW".split()
# the 68000's search is written for these values; search_layout_ok() in c/search.c asks for them
FORM = {"FUT3": "!T_FUT3", "LMPG": "T_LMPG <= 4", "NULLM": "!T_NULLM", "LMRQ": "T_LMRQ == 1", "CORR": "!T_CORR", "ROOT": "!T_ROOT", "IIR": "!T_IIR", "BADC": "!T_BADC"}


def read(name):
    with open(os.path.join(WILLI, name)) as f:
        return f.read()


def module(name):
    spec = importlib.util.spec_from_file_location("m", os.path.join(WILLI, name))
    m = importlib.util.module_from_spec(spec)
    keep, sys.stdout = sys.stdout, open(os.devnull, "w")        # gen_lmr.py writes its table
    sys.path.insert(0, os.path.dirname(os.path.join(WILLI, name)))
    try:
        spec.loader.exec_module(m)
    finally:
        sys.stdout = keep
    return m


def main():
    wrong = []

    def same(name, value, where, there):
        if value != there:
            wrong.append("T_%s is %s in c/tune.h and %s in %s" % (name, value, there, where))
    hand, net = {}, {}
    for two, name, values in re.findall(r"^TUNE(2?)\(T_(\w+), ([^)]*)\)", read("c/tune.h"), re.M):
        v = [int(x) for x in values.split(",")]
        hand[name], net[name] = v[0], v[-1]
        if len(v) != (2 if two else 1):
            wrong.append("T_%s: %d values" % (name, len(v)))
    tuned, layout, search = module("m68k/gen/search000.py").TUNED, read("m68k/layout.h"), read("c/search.c")
    layout = {n: int(v) for n, v in re.findall(r"^#define ASM_T_(\w+) (-?\d+)$", layout, re.M)}
    asked = re.search(r"static int search_layout_ok\(void\)\n\{(.*?)\n\}", search, re.S).group(1)
    for name, v in tuned.items():
        same(name, net.get(name), "m68k/gen/search000.py", v)
        same(name, net.get(name), "m68k/layout.h", layout.get(name))
        if not re.search(r"\bT_%s == ASM_T_%s\b" % (name, name), asked):
            wrong.append("search_layout_ok() does not ask for T_%s" % name)
    if set(layout) != set(tuned):
        wrong.append("m68k/layout.h and search000.py name different constants")
    for name, text in FORM.items():
        if text not in asked:
            wrong.append("search_layout_ok() does not ask for %s" % text)
    tables = {t[0]: t[1:3] for t in module("tools/gen_lmr.py").TABLES}
    for table, values in (("lmr_table", hand), ("lmr_table_net", net)):
        base, divisor = tables[table]
        same("LMRA", values["LMRA"], "tools/gen_lmr.py, %s" % table, round(100 * base, 6))
        same("LMRB", values["LMRB"], "tools/gen_lmr.py, %s" % table, round(100 * divisor, 6))
        text = "= floor(%g + ln d * ln m / %g). */\nstatic const unsigned char %s[" % (base, divisor, table)
        if text not in read("c/lmr.h"):
            wrong.append("c/lmr.h is not made from tools/gen_lmr.py's %s" % table)
    routines = sorted(glob.glob(os.path.join(WILLI, "m68k", "68*", "qsearch*.s")))
    for path in routines:
        there = [int(x) for x in re.findall(r"^\t(?:addl|subl) #(\d{3}),d[01]$", read(path), re.M)]
        if not there:
            wrong.append("%s: no delta margin found" % os.path.relpath(path, WILLI))
        for v in there:
            same("DELTA", net["DELTA"], os.path.relpath(path, WILLI), v)
    places = {n: sum(n in p for p in (tuned, FORM, C_ONLY, ("LMRA", "LMRB", "DELTA"))) for n in net}
    for name, n in places.items():
        if n != 1:
            wrong.append("T_%s: tests/constants.py has it in %d of its lists" % (name, n))
    for name in C_ONLY:
        if name not in net:
            wrong.append("T_%s is not in c/tune.h any more" % name)
    if wrong or not net or not routines:
        print("constants: " + "\nconstants: ".join(wrong or ["nothing read"]))
        return 1
    print("constants: %d of c/tune.h, %d of them in the 68000's search, 2 in the reductions' table, 1 in %d quiescence routines: each the same in all its places"
          % (len(net), len(tuned), len(routines)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
