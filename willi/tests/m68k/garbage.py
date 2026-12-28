#!/usr/bin/env python3
"""garbage: the 68000 routines called with rubbish in every register that is not theirs to read.

A routine that leaves half a register as its caller had it, and then reads all of it, works or fails by what a compiler kept there.
gen_evasions_68k did (26 Dec 2026), and no test that calls it from one build can see that. Here each global entry of the
routines gets a stub in front of it:
  _name     (C convention: arguments on the stack)   d0-d7 and a0-a6 filled; d2-d7 and a2-a6 are the caller's again on return
  _name_r   (register entries, docs/ABI.md)          the same but for a3, a4 and the arguments in ARGS
On return the scratch registers are filled once more, for a caller that reads what a call has destroyed. The values change with
every call. The results must be those of the program without the stubs: the same nodes, moves and scores.

  python3 tests/m68k/garbage.py --tree TREE --runner PATH --out DIR --main FILE.c --args "bench 0" "bench 1" [--only NAME,..]

builds the program of FILE.c (as run.py builds, options constant) with and without the stubs, runs both, and compares.
integrity.py --garbage uses the stubs too. Our own code, MIT licence.
"""
import argparse
import importlib.util
import os
import re
import subprocess
import sys

DATA = ["d%d" % i for i in range(8)]
ADDR = ["a%d" % i for i in range(7)]
REGS = DATA + ADDR
# the arguments of the register entries, a3 and a4 apart; an entry that is not here is an error
ARGS = {"see_ge": "d0 d1", "see_go": "d2 d3 a1 a2", "see_attacker": "d0 d1 a0", "gen_captures": "a0", "gen_captures_keys": "a0 a1 d0",
        "make_move": "d0", "unmake_move": "", "evaluate": "", "evaluate_hand": "", "legal_not_in_check": "d0", "gives_check": "d0", "net_eval": "",
        "qsearch_tt": "d0 d1 a0 a1 a5", "qsearch_child": "d0 d1 d2 a0 a1", "net_peek": "d0 a0 a1 a2", "attacked": "a1 d0 d1", "king_steps": "d0", "threatens": "d0"}
# those that change fewer registers than the convention lets them, as their callers know: what they keep
KEPT = {"attacked": "d2 d3 d4 d5 d6 d7 a2 a3 a4 a5 a6".split(), "king_steps": "d1 d2 d3 d4 d5 d6 d7 a0 a1 a2 a3 a4 a5 a6".split()}
# those that may come back one word behind their return address (docs/ABI.md)
SKIPS = {"qsearch_child"}
stubs = []                                                          # the entries that got one


def entries(text):
    """The global labels before code."""
    names = re.findall(r"^\t\.globl (_\w+)", text, re.M)
    for n in names:
        m = re.search(r"^%s:\n((?:\w+:\n|\|.*\n)*)\t(\S+)" % n, text, re.M)
        if m and not m.group(2).startswith("."):
            yield n


def stub(name):
    r = re.sub(r"_68k_r$", "", name[1:]) if name.endswith("_r") else None
    args = () if r is None else ("a3 a4 " + ARGS[r]).split()
    if r in KEPT:
        back = KEPT[r]
    elif r is None:
        back = "d2 d3 d4 d5 d6 d7 a2 a3 a4 a5".split()
    else:
        back = "d4 d5 d6 d7 a3 a4 a5".split()
    fill = [x for x in REGS if x not in args]
    t = "%s:\n\tmovl a6,-(a7)\n\tmovl _garbage_sp,a6\n\taddl #_garbage_stack,a6\n" % name
    t += "\tmovl 4(a7),(a6)+\n\tmovl (a7)+,(a6)+\n\tmoveml #<a0,a1,a2,a3,a4,a5,d0,d1,d2,d3,d4,d5,d6,d7>,(a6)\n"
    t += "\taddl #64,_garbage_sp\n\tmovl #Lgb_back%s,(a7)\n" % name
    # a step of its own for each register; every fourth call or so the upper halves come out all ones or all noughts
    for i in range(15):
        t += "\taddl #0x%x,_garbage+%d\n" % ((0x9e3779b9 * (2 * i + 1)) & 0xffffffff, 4 * i)
    for x in fill:
        t += "\tmovl _garbage+%d,%s\n" % (4 * REGS.index(x), x)
    if "a6" not in fill:
        t += "\tmovl -4(a6),a6\n"
    t += "\tjmp Lgb_real%s\nLgb_back%s:\n" % (name, name)
    if r in SKIPS:
        t += "\tbras Lgb_word%s\n\tmovl a6,-(a7)\n\tmovl _garbage_sp,a6\n\taddl #_garbage_stack-64,a6\n\taddql #2,(a6)\n" % name
        t += "\tmovl (a7)+,a6\nLgb_word%s:\n" % name
    t += "\tmovl a6,-(a7)\n\tsubl #64,_garbage_sp\n\tmovl _garbage_sp,a6\n\taddl #_garbage_stack,a6\n\tmovl (a6),(a7)\n"
    for x in REGS[:-1]:
        if x in back:
            t += "\tmovl %d(a6),%s\n" % (8 + 4 * REGS.index(x), x)
        elif x != "d0":
            t += "\tmovl _garbage+%d,%s\n" % (4 * REGS.index(x), x)
    return t + "\tmovl 4(a6),a6\n\ttstl d0\n\trts\n"


def with_stubs(text, only=None):
    add = ""
    for n in list(entries(text)):
        if only and n not in only:
            continue
        text = text.replace("\n%s:\n" % n, "\nLgb_real%s:\n" % n, 1)
        add += stub(n)
        stubs.append(n)
    if add:
        text += "\t.text\n\t.align 1\n" + add + "\t.comm _garbage,64\n\t.comm _garbage_sp,4\n\t.comm _garbage_stack,131072\n"
    return text


def patch(module, only=None):
    """module.sh() turns a routine's file into the form of GNU as (dnix2gas.py): put the stubs in before."""
    real = module.sh

    def sh(cmd, **kw):
        if len(cmd) == 5 and os.path.basename(cmd[3]) == "dnix2gas.py":
            with open(cmd[4]) as f:
                text = with_stubs(f.read(), only)
            tmp = "/dev/stdin"
            r = subprocess.run(cmd[:4] + [tmp], input=text, capture_output=True, text=True)
            if r.returncode:
                raise SystemExit("garbage.py: %s\n%s" % (cmd[4], r.stderr))
            return r.stdout
        return real(cmd, **kw)
    module.sh = sh
    return real


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--tree", required=True)
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--main", required=True)
    ap.add_argument("--args", nargs="+", required=True)
    ap.add_argument("--only", help="stubs for these entries alone (comma between), to find the one that reads rubbish")
    a = ap.parse_args()
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("run68k", os.path.join(a.tree, "tests", "m68k", "run.py"))
    run = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(run)
    os.makedirs(a.out, exist_ok=True)
    extra = ["-I" + os.path.dirname(os.path.abspath(a.main)), "-DWILLI_PAWN_ENTRIES=128",
             "-DWILLI_FIXED_OPTIONS=.qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1"]
    plain = run.build(a.cc, a.out, "68000-a500", "asm", mains=[a.main], extra=extra, name="plain")
    real = patch(run, a.only.split(",") if a.only else None)
    filled = run.build(a.cc, a.out, "68000-a500", "asm", mains=[a.main], extra=extra, name="garbage")
    run.sh = real
    print("%d entries with a stub: %s" % (len(stubs), " ".join(n[1:] for n in stubs)))
    bad = 0
    for args in a.args:
        out = []
        for elf in (plain, filled):
            r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "4", elf] + args.split(), capture_output=True, text=True, errors="replace")
            # the fourth word of a P line is its clocks
            out.append([" ".join(w for i, w in enumerate(x.split()) if i != 3) for x in r.stdout.splitlines()])
            if r.returncode:
                print("  %s: %s ended with %d: %s" % (args, os.path.basename(elf), r.returncode, (r.stderr.splitlines() or ["?"])[0]))
        same = out[0] == out[1] and len(out[0]) > 0
        bad += not same
        print("%s: %d lines, %s" % (args, len(out[0]), "the same with rubbish in the registers" if same else "DIFFERENT"))
        if not same:
            for x, y in list(zip(out[0], out[1] + ["(nothing)"] * len(out[0]))):
                if x != y:
                    print("    plain   %s\n    garbage %s" % (x, y))
                    break
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
