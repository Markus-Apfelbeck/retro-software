#!/usr/bin/env python3
"""build_uci: Willi's UCI engine as a freestanding 68k program for tools/m68k-run, in machine time.

  python3 tests/m68k/build_uci.py --cc m68k-linux-gnu-gcc [--cpu 68040] [--mhz 25] [--profile full]
                                  [--hash-mb 8] [--out DIR]

The engine's core, its routine set for the processor (tests/m68k/run.py's targets: the 68000 set
for the 68000 and 68010, the 68020-030 set for the 68020 and 68030, the 68020-040 set for the
68040), uci/uci.c and tests/m68k/uci68k.c, linked with the test library (libc.c) whose clock runs
at the given rate (-DWILLI_M68K_HZ). The routines run alone (-DASM68K), as on the real machine.
The profile is c/config.h's (full, light or willi-I); the table's default size is --hash-mb
(UCI "Hash" changes it). The program's path is printed; it is DIR/<cpu>-<profile>-<mhz>mhz.elf.

Our own code, MIT licence.
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run  # noqa: E402  (the identity runs' build: the same flags and routine sets)

PROFILES = {"full": 2, "light": 1, "willi-I": 0}
CPUS = {"68000": "68000", "68010": "68000", "68020": "68020", "68030": "68030", "68040": "68040"}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--cpu", default="68040", choices=sorted(CPUS))
    ap.add_argument("--mhz", type=int, default=25)
    ap.add_argument("--profile", default="full", choices=sorted(PROFILES))
    ap.add_argument("--hash-mb", type=int, default=8)
    ap.add_argument("--out", default=os.path.join(run.WILLI, "build", "uci68k"))
    a = ap.parse_args()
    target = CPUS[a.cpu]
    flags = [f for f in run.TARGETS[target]["flags"] if f != "-DDNIX" or a.cpu in ("68000", "68010")]
    name = "%s-%s-%dmhz" % (a.cpu, a.profile, a.mhz)
    extra = ["-DWILLI_PROFILE=%d" % PROFILES[a.profile], "-DWILLI_M68K_HZ=%dul" % (a.mhz * 1000000),
             "-DWILLI_M68K_CLOCK_LINES"]
    elf = run.build(a.cc, a.out, target, "asm", mains=[os.path.join(run.WILLI, "uci", "uci.c"),
                                                     os.path.join(HERE, "uci68k.c")],
                    extra=extra, name=name, flags=flags, tt_mb=a.hash_mb)
    print(elf)
    return 0


if __name__ == "__main__":
    sys.exit(main())
