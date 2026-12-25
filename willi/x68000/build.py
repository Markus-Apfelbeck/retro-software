#!/usr/bin/env python3
"""build: CalcSim Chess X68000 -- the Human68k program and its floppy.

  python3 x68000/build.py [--cc m68k-linux-gnu-gcc] [--out DIR]

Builds, from the tree's engine, board68k/ and x68000/:

  DIR/chess.elf       the program as linked at address 0, its relocations kept
  DIR/CHESS.X         the Human68k program (tools/elf2x.py; the relocations checked against a second link)
  DIR/calcsim-chess-x68000.xdf
                      a 1232 KB floppy with CHESS.X, README.TXT and the licence (tools/mkxdf.py): a disk for the
                      second drive, beside one that starts Human68k
  DIR/chess-m68k.elf  the same program with tests/m68k's start-up code and system calls, for tools/m68k-run's
                      68000 model (board68k/test.py)

The engine is built as that of the Amiga 500's 2026.9: the light profile, the 68000 routines alone, GCC with
-fno-store-merging, a table of 256 KB; so it searches the same nodes. The products are reproducible: the same
sources and compiler give the same bytes; their SHA-256 sums are printed and written to DIR/SHA256SUMS.

Our own code, MIT licence.
"""
import argparse
import concurrent.futures
import hashlib
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(HERE)
BOARD = os.path.join(WILLI, "board68k")
M68K = os.path.join(WILLI, "tests", "m68k")
sys.path.insert(0, M68K)
import run  # noqa: E402  (the 68k test build's flags, core list and routine set)

STACK = 104 * 1024                      # machine_config.h, MACHINE_STACK
SHIFT = 0x12340                         # the second link, for elf2x --check
ENGINE_FLAGS = ["-m68000", "-fno-store-merging", "-DASM68K", "-DWILLI_TT_KB=256",
                "-DWILLI_NET=0"]        # Willi II.4 light: the hand-set evaluation, no network in the program


def sh(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("build.py: %s\n%s%s" % (" ".join(cmd), r.stdout, r.stderr))
    return r.stdout


def compile_all(cc, d, x68, jobs_at_once):
    """The objects for Human68k or for the 68000 model: the engine, its routines, the game, the library."""
    os.makedirs(d, exist_ok=True)
    defs = ["-DWILLI_M68K_HZ=10000000ul"] + (["-DWILLI_SYS_EXTERN"] if x68 else [])
    cflags = [cc] + ENGINE_FLAGS + run.COMMON + ["-Wall", "-std=gnu89", "-I" + os.path.join(WILLI, "c"), "-I" + WILLI,
                                                 "-I" + BOARD, "-I" + (HERE if x68 else os.path.join(BOARD, "host"))] + defs
    sources = [os.path.join(WILLI, "c", n + ".c") for n in run.CORE]
    sources += [os.path.join(BOARD, n + ".c") for n in ["game", "view"] + (["sys"] if x68 else ["screen_script"])]
    if x68:
        sources += [os.path.join(HERE, n + ".c") for n in ("screen", "x68machine")]
    objs = [os.path.join(d, "start.o")]
    jobs = [[cc, "-m68000", "-c", "-Wa,--register-prefix-optional",
             os.path.join(HERE, "x68os.s") if x68 else os.path.join(M68K, "crt0.s"), "-o", objs[0]]]
    for s in sources:
        objs.append(os.path.join(d, os.path.basename(s)[:-2] + ".o"))
        jobs.append(cflags + ["-c", s, "-o", objs[-1]])
    objs.append(os.path.join(d, "libc.o"))
    jobs.append([cc] + ENGINE_FLAGS[:2] + run.COMMON + defs + ["-fno-builtin", "-fno-tree-loop-distribute-patterns",
                                                               "-c", os.path.join(M68K, "libc.c"), "-o", objs[-1]])
    sdir = os.path.join(WILLI, "m68k", "68000")
    for s in sorted(os.listdir(sdir)):
        if s == "net.s":
            continue                    # the network's routines: see WILLI_NET above
        src = os.path.join(d, s)
        with open(src, "w") as f:
            f.write(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "m68k", "gen", "dnix2gas.py"), os.path.join(sdir, s)]))
        objs.append(os.path.join(d, "asm_" + s[:-2] + ".o"))
        jobs.append([cc, "-m68000", "-c", "-Wa,--register-prefix-optional", src, "-o", objs[-1]])
    with concurrent.futures.ThreadPoolExecutor(jobs_at_once) as pool:
        list(pool.map(sh, jobs))
    return objs


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--out", default=os.path.join(WILLI, "build-x68000"))
    ap.add_argument("--jobs", type=int, default=8)
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    path = lambda name: os.path.join(out, name)

    objs = compile_all(a.cc, path("obj-x68000"), True, a.jobs)
    link = [a.cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-Wl,--emit-relocs,-N,--build-id=none,--no-warn-rwx-segments"]
    for name, at in (("chess.elf", 0), ("chess-moved.elf", SHIFT)):
        sh(link + ["-Wl,--defsym=SHIFT=%#x" % at, "-T", os.path.join(HERE, "link.ld"), "-o", path(name)] + objs)
    print(sh([sys.executable, "-B", os.path.join(WILLI, "tools", "elf2x.py"), path("chess.elf"), path("CHESS.X"), str(STACK),
              "--check", path("chess-moved.elf"), str(SHIFT)]).strip())

    for name, source in (("README.TXT", os.path.join(HERE, "README.TXT")), ("LICENSE.TXT", os.path.join(WILLI, "LICENSE"))):
        with open(source, "rb") as f, open(path(name), "wb") as g:
            g.write(f.read().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n") + b"\x1a")
    xdf = path("calcsim-chess-x68000.xdf")
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "mkxdf.py"), xdf, "CHESS"]
             + ["%s=%s" % (n, path(n)) for n in ("CHESS.X", "README.TXT", "LICENSE.TXT")]).strip())

    objs = compile_all(a.cc, path("obj-m68k"), False, a.jobs)
    sh([a.cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(M68K, "link.ld"),
        "-Wl,-N,--build-id=none,--no-warn-rwx-segments", "-o", path("chess-m68k.elf")] + objs)

    sums = []
    for name in ("CHESS.X", "calcsim-chess-x68000.xdf", "chess-m68k.elf"):
        with open(path(name), "rb") as f:
            sums.append("%s  %s" % (hashlib.sha256(f.read()).hexdigest(), name))
    with open(path("SHA256SUMS"), "w") as f:
        f.write("\n".join(sums) + "\n")
    print("\n".join(sums))
    return 0


if __name__ == "__main__":
    sys.exit(main())
