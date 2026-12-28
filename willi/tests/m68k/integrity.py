#!/usr/bin/env python3
"""integrity: does a search leave the board as it found it? (integrity.c, on the exact 68000)

Links integrity.c with the objects of the A500 program's engine as TREE/amiga/build.py makes them, runs it on command files
(integrity_games.py writes them, one independent part a file) and appends a line for each part to RESULTS. A program that ends early
or hangs is a finding as well: the place is reported, and the part goes on with the next position.

  python3 tests/m68k/integrity.py --tree TREE --runner PATH --out DIR --jobs 4 --results FILE PART...

Our own code, MIT licence.
"""
import argparse
import collections
import concurrent.futures
import datetime
import importlib.util
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
KINDS = {"g": "recorded games replayed", "a": "games played on from an opening", "c": "in check", "d": "double check",
         "e": "check answered by en passant", "r": "castling right lost", "p": "promotion with check", "n": "few men",
         "k": "king on the edge or in a corner", "i": "pinned men", "m": "extreme material", "l": "pawns against a king alone", "x": "the reported position"}


def build(tree, cc, out, rubbish=False):
    """The program; the engine's objects and flags are those of the tree's own amiga/build.py."""
    os.makedirs(out, exist_ok=True)
    spec = importlib.util.spec_from_file_location("willi_build", os.path.join(tree, "amiga", "build.py"))
    b = importlib.util.module_from_spec(spec)
    pool = concurrent.futures.ThreadPoolExecutor
    spec.loader.exec_module(b)
    b.concurrent.futures.ThreadPoolExecutor = lambda n: pool(2)     # the load this test may put on the machine
    if rubbish:
        sys.path.insert(0, HERE)
        import garbage
        garbage.patch(b)
    objs = b.compile_all(cc, os.path.join(out, "obj"), "m68k")
    b.concurrent.futures.ThreadPoolExecutor = pool
    keep = [n + ".o" for n in b.run.CORE] + ["start.o", "libc.o"]
    objs = [o for o in objs if os.path.basename(o) in keep or os.path.basename(o).startswith("asm_")]
    main = os.path.join(out, "integrity.o")
    late = 1 if "-DWILLI_LATE_SUMS=1" in b.ENGINE_FLAGS else 0
    b.run.options.write(out)            # a500_options.h, from amiga/a500.c
    b.sh([cc] + b.ENGINE_FLAGS + b.run.COMMON + b.SECTIONS
         + ["-std=gnu89", "-I" + out, "-I" + os.path.join(tree, "c"), "-I" + tree, "-DWILLI_LATE_SUMS_HERE=%d" % late, "-c",
            os.path.join(HERE, "integrity.c"), "-o", main])
    elf = os.path.join(out, "integrity.elf")
    b.sh([cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(b.M68K, "link.ld"),
          "-Wl,--gc-sections,-N,--build-id=none,--no-warn-rwx-segments", "-o", elf] + objs + [main])
    return elf


def run_part(a, elf, part):
    lines = open(part).read().splitlines()
    total, found, odd, base, ended = collections.defaultdict(lambda: [0] * 5), [], [], 0, 0
    while True:
        try:
            r = subprocess.run(["nice", "-n", "10", a.runner, "--cpu", "68000", "--ram", "4", elf], input="\n".join(lines[base:]) + "\n",
                               capture_output=True, text=True, errors="replace", timeout=a.timeout)
            text, err = r.stdout, r.stderr
        except subprocess.TimeoutExpired as e:
            text, err = [x.decode(errors="replace") if isinstance(x, bytes) else x or "" for x in (e.stdout, e.stderr)]
            err = "no end in %d s; " % a.timeout + err
        rows, at, k = text.splitlines(), 0, "?"
        for x in rows:
            t = x.split()
            if not t:
                continue
            if t[0] == "@" and len(t) == 3:
                if int(t[1]) != at:
                    at = int(t[1])
                    k = kind_at(lines, base + at)
                total[k][0] += 1
                total[k][1] += int(t[2])
            elif t[0] == "=" and len(t) == 4:
                total[k][2] += int(t[1])
                total[k][3] += t[2] != "0"
                total[k][4] += int(t[3])
            elif t[0] == "D":
                found.append(x)
            elif t[0] == "?":
                odd.append(x)
        if rows and rows[-1].startswith("E "):
            break
        total[k][3] += 1
        ended += 1
        where = base + at
        back = next(i for i in range(where - 1, -1, -1) if lines[i][0] in "TC")
        found.append("D %s ENDED EARLY in the search of line %d (%s), after %s: %s" % (
            lines[back][2], where, lines[where - 1], lines[back][4:], (err.strip().splitlines() or ["?"])[0]))
        base = next((i for i in range(where, len(lines)) if lines[i][0] in "TC"), len(lines))
        if base >= len(lines) or ended > a.restarts:
            break
    return part, total, found, odd, ended


def kind_at(lines, n):
    for i in range(min(n, len(lines)) - 1, -1, -1):
        if lines[i][0] in "TC":
            return lines[i][2]
    return "?"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--tree", default=os.path.dirname(os.path.dirname(HERE)))
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--results", required=True)
    ap.add_argument("--name", default="")
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--timeout", type=int, default=600)
    ap.add_argument("--restarts", type=int, default=50)
    ap.add_argument("--elf", help="a program built before")
    ap.add_argument("--garbage", action="store_true", help="rubbish in the registers at every entry of a routine (garbage.py)")
    ap.add_argument("parts", nargs="+")
    a = ap.parse_args()
    elf = a.elf or build(os.path.abspath(a.tree), a.cc, a.out, a.garbage)
    all_, bad = collections.defaultdict(lambda: [0] * 5), 0
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        for part, total, found, odd, ended in pool.map(lambda p: run_part(a, elf, p), a.parts):
            s = [sum(v[i] for v in total.values()) for i in range(5)]
            bad += len(found) + len(odd)
            for k, v in total.items():
                all_[k] = [x + y for x, y in zip(all_[k], v)]
            stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
            text = "%s %s %s: %d searches, %d in check, %d nodes, %d network sums counted, %d searches with a difference (%d lines), %d ended early%s\n" % (
                stamp, a.name, os.path.basename(part), s[0], s[1], s[2], s[4], s[3], len(found), ended,
                "" if not odd else ", %d ODD (the test itself)" % len(odd))
            text += "".join("    " + x + "\n" for x in found[:12] + odd[:5])
            with open(a.results, "a") as f:
                f.write(text)
            print(text, end="", flush=True)
    print("all parts, by kind: searches, in check, nodes, searches with a difference")
    for k, v in sorted(all_.items()):
        print("  %-34s %7d %7d %10d %5d" % (KINDS.get(k, k), v[0], v[1], v[2], v[3]))
    t = [sum(v[i] for v in all_.values()) for i in range(4)]
    print("  %-34s %7d %7d %10d %5d" % ("together", *t))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
