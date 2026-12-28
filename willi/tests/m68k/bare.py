#!/usr/bin/env python3
"""bare: pawns against a king alone have the same value and the same searches in the 68000's routines as in the C (bare.c).

  python3 tests/m68k/bare.py [--cc m68k-linux-gnu-gcc] [--runner m68k-run] [--out DIR] [--boards 1500] [--depth 3]

At least 1,000 such boards, or it is a failure; and the runner's profile must show that the routine halved the value for them, above 0 and below.
Our own code, MIT licence.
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


def build(a, name, variant):
    return run.build(a.cc, a.out, "68000-a500", variant, mains=[os.path.join(HERE, "bare.c")], name=name, extra=OPTIONS)


def passes(a, elf, profile):
    """How often the value was halved, and how often one below 0 (net.s, Lnt_pawns_bare to Lnt_half)."""
    with open(profile) as f:
        count = {int(w[0], 16): int(w[1]) for w in (line.split() for line in f)}
    text = subprocess.run([a.cc.replace("gcc", "objdump"), "-d", "--no-show-raw-insn", elf], capture_output=True, text=True, check=True).stdout
    first = lambda label, skip: [int(x, 16) for x in re.findall(r"^ *([0-9a-f]+):\s", text.split("<%s>:" % label)[1], re.M)[:8]][skip]
    return count.get(first("Lnt_half", 0), 0), count.get(first("Lnt_pawns_bare", 5), 0)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", default="m68k-run")
    ap.add_argument("--out", default="build")
    ap.add_argument("--timeout", type=int, default=1200)
    ap.add_argument("--boards", type=int, default=1500)
    ap.add_argument("--depth", type=int, default=3)
    a = ap.parse_args()
    got, profile = {}, os.path.join(a.out, "bare-profile.txt")
    for variant in ("c", "asm"):
        elf = build(a, "bare-" + variant, variant)
        try:
            r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "8"] + (["--profile", profile] if variant == "asm" else []) + [elf, str(a.boards), str(a.depth)],
                               capture_output=True, text=True, timeout=a.timeout)
        except subprocess.TimeoutExpired:
            print("bare: %s did not end in %d s" % (variant, a.timeout))
            return 1
        got[variant] = r.stdout.splitlines()
        if r.returncode != 0 or not got[variant] or got[variant][-1][0] != "E" or any(x[0] == "?" for x in got[variant]):
            sys.stderr.write("bare: %s ended early\n" % variant + r.stdout[-400:] + r.stderr)
            return 1
    differ = [(x, y) for x, y in zip(got["c"], got["asm"]) if x != y]
    for x, y in differ[:6]:
        print("bare: C   " + x + "\nbare: 68k " + y)
    halved, below = passes(a, elf, profile)
    boards = sum(x.startswith("B bare") for x in got["c"])
    print("bare: %d boards of pawns against a king alone and %d with one man more, to depth %d: %d differ; the routine halved the value %d times, %d of them below 0"
          % (boards, len(got["c"]) - 1 - boards, a.depth, len(differ), halved, below))
    return 1 if differ or boards < 1000 or halved < boards or not 0 < below < halved or len(got["c"]) != len(got["asm"]) else 0


if __name__ == "__main__":
    sys.exit(main())
