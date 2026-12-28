#!/usr/bin/env python3
"""gametest: a whole game on the 68000 model with the A500 program's engine, the assembly routines alone (gametest.c).

  python3 tests/m68k/gametest.py [--cc m68k-linux-gnu-gcc] [--runner m68k-run] [--out DIR]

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
    a = ap.parse_args()
    elf = run.build(a.cc, a.out, "68000-a500-fixed", "asm", mains=[os.path.join(HERE, "gametest.c")], extra=["-DWILLI_PAWN_ENTRIES=128"], name="gametest")
    r = subprocess.run([a.runner, "--cpu", "68000", elf], capture_output=True, text=True)
    sys.stdout.write(r.stdout)
    if r.returncode != 0:
        sys.stderr.write(r.stderr)
    return r.returncode


if __name__ == "__main__":
    sys.exit(main())
