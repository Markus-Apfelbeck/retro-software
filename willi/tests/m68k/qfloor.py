#!/usr/bin/env python3
"""qfloor: on a small stack the quiescence stops at a floor of its own (c/search.c, search_stack_low), and does so as the C (qfloor.c).

  python3 tests/m68k/qfloor.py --cc m68k-linux-gnu-gcc --runner PATH --out DIR [--faults]

1. A node is below the floor from a given ply on, in C and in the routine, where one instruction is exchanged for it: `cmpl _search_stack_low,a7` with its
   JCS for `cmpw _test_low,d6` with JGE. Every node, move, score, table and history of whole searches as the C; and the runner's profile has to show that nodes
   out of check and in check stopped there, each a thousand times or more, else the comparison says nothing.
2. The routine as it is, with floors set high, on a painted stack: nothing is written more than ROOM bytes below the quiescence's floor. By the code it
   can be 2,150: a frame, and from it the evaluation by hand. What the system needs besides is no matter of this test (amiga/a500.c, SEARCH_QUIET).
--faults plants faults in copies of the routine: each has to be found by 1 or by 2.

Our own code, MIT licence.
"""
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import run  # noqa: E402

OPTIONS = ["-DWILLI_FIXED_OPTIONS=.qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1", "-DWILLI_PAWN_ENTRIES=128"]
ROOM = 2200
OPEN, CHECK = "\tcmpl _search_stack_low,a7\n\tjcs Lqs_out\n", "\tcmpl _search_stack_low,a7\n\tjcs Lqs_deep\n"
FAULTS = {
    "no-floor": ((OPEN, ""), (CHECK, "")),
    "no-floor-in-check": ((CHECK, ""),),
    "wrong-side": ((OPEN, OPEN.replace("jcs", "jcc")), (CHECK, CHECK.replace("jcs", "jcc"))),
    "value-in-check": ((CHECK, CHECK.replace("Lqs_deep", "Lqs_ret0")),),
    "stored": ((OPEN, "\tcmpl _search_stack_low,a7\n\tjcc Lqs_fault\n\tmovl d0,d7\n\tjra Lqs_best\nLqs_fault:\n"),),
}


def build(a, name, variant, ply, fault=()):
    core, real = run.CORE, run.routine_files

    def files(which, flags):
        r = real(which, flags)
        for i, f in enumerate(r):
            if os.path.basename(f) == "qsearchtt.s":
                with open(f) as g:
                    s = g.read()
                if s.count(OPEN) != 1 or s.count(CHECK) != 1:
                    raise SystemExit("qfloor.py: the floor's two questions are not in " + f)
                for text, bad in fault:
                    s = s.replace(text, bad)
                if ply:
                    s = s.replace("\tcmpl _search_stack_low,a7\n\tjcs ", "\tcmpw _test_low,d6\n\tjge ").replace("\tcmpl _search_stack_low,a7\n\tjcc ", "\tcmpw _test_low,d6\n\tjlt ")
                d = os.path.join(a.out, name + "-routine")
                os.makedirs(d, exist_ok=True)
                r[i] = os.path.join(d, "qsearchtt.s")
                with open(r[i], "w") as g:
                    g.write(s)
        return r
    run.CORE = [n for n in core if n != "search"]                   # qfloor.c includes it
    run.routine_files = files
    try:
        return run.build(a.cc, a.out, "68000-a500", variant, mains=[os.path.join(HERE, "qfloor.c")], name=name,
                         extra=OPTIONS + ["-I" + HERE] + (["-DQFLOOR_PLY"] if ply else []))
    finally:
        run.CORE, run.routine_files = core, real


def lines(a, elf, more=()):
    r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "4"] + list(more) + [elf], capture_output=True, text=True, errors="replace", timeout=a.timeout)
    rows = r.stdout.splitlines()
    return rows if r.returncode == 0 and rows and rows[-1] == "E" and not any(x[0] == "?" for x in rows) else ["ended early: " + (r.stderr.splitlines() or rows or ["?"])[0]]


def stopped(a, elf, profile):
    """How often each question for the floor was asked, and answered with yes."""
    count = {}
    with open(profile) as f:
        for line in f:
            w = line.split()
            count[int(w[0], 16)] = int(w[1])
    low = [l.split()[0] for l in subprocess.run([a.cc.replace("gcc", "nm"), elf], capture_output=True, text=True, check=True).stdout.splitlines() if l.endswith(" _test_low")][0]
    text = subprocess.run([a.cc.replace("gcc", "objdump"), "-d", "--no-show-raw-insn", elf], capture_output=True, text=True, check=True).stdout
    code = [(int(m[1], 16), m[2]) for m in re.finditer(r"^\s*([0-9a-f]+):\t(.*)$", text, re.M)]
    at = [i for i, (_, t) in enumerate(code) if re.match(r"cmpw 0*%s\b.*,%%d6" % low.lstrip("0"), t)]
    return [(count.get(code[i][0], 0), count.get(code[i + 1][0], 0) - count.get(code[i + 2][0], 0)) for i in at]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", default="m68k-run")
    ap.add_argument("--out", default="build")
    ap.add_argument("--timeout", type=int, default=1200)
    ap.add_argument("--faults", action="store_true")
    a = ap.parse_args()
    want = lines(a, build(a, "qfloor-c", "c", True))

    def ask(name, fault):
        profile = os.path.join(a.out, name + ".profile")
        elf = build(a, name, "asm", True, fault)
        got = lines(a, elf, ["--profile", profile])
        met = stopped(a, elf, profile) if len(got) > 1 else []
        differ = sum(x != y for x, y in zip(want, got)) + abs(len(want) - len(got))
        deep = lines(a, build(a, name + "-stack", "asm", False, fault))
        m = re.match(r"D (\d+) searches, deepest (-?\d+) ", deep[0])
        return got, met, differ, (int(m[1]), int(m[2])) if m else (0, 1 << 30), deep

    got, met, differ, (n, most), deep = ask("qfloor-68k", ())
    nodes = sum(int(x.split()[5]) for x in got if x[0] == "=")
    seen = len(met) == 2 and all(yes >= 1000 and yes < asked for asked, yes in met)
    ok = not differ and seen and n > 0 and 0 < most <= ROOM and len(want) > 1
    print("qfloor: %d searches, %d nodes, %d lines differ from the C; stopped at the floor: out of check %s, in check %s; on %d painted stacks at most %d bytes below the floor (%d allowed)%s"
          % ((len(got) - 1, nodes, differ) + tuple("%d of %d" % (yes, asked) for asked, yes in (met if len(met) == 2 else [(0, 0)] * 2)) + (n, most, ROOM, "" if ok else ": FAILED")))
    for name, fault in FAULTS.items() if a.faults else ():
        _, _, differ, (n, most), deep = ask("fault-" + name, fault)
        found = differ > 0 or most > ROOM
        ok &= found
        print("qfloor: the fault %s: %s (%d lines differ; %s)" % (name, "found" if found else "NOT FOUND", differ, "%d bytes below the floor" % most if n else deep[0][:80]))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
