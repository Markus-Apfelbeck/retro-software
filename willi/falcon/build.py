#!/usr/bin/env python3
"""build: CalcSim Chess Falcon -- the GEM program for the Atari Falcon030.

  python3 falcon/build.py [--cc m68k-linux-gnu-gcc] [--out DIR]

Builds DIR/chess.elf, the program as linked at 0 with its relocations, and DIR/CHESS.PRG, the file GEMDOS loads
(tools/elf2prg.py; the relocations checked against a second link at another address), and the floppy
DIR/calcsim-chess-falcon.st with the program, its README and the licence (tools/mkst.py). DIR/chess-m68k.elf is the
same engine and game with tests/m68k's start-up code and system calls, for tools/m68k-run's 68030 (board68k/test.py).

The engine is Willi II.4 light, the profile and the tables of the 68000 machines (-DWILLI_PROFILE=1, -DWILLI_SMALL=1)
with the 68030's routines alone (m68k/68020-030, -DASM68K) and a table of 256 KB. No instruction of a coprocessor
may stand in the program, for a Falcon has none unless its owner added it; the build reads its own disassembly for that.

The same sources and compiler give the same bytes; their SHA-256 is printed and written to DIR/SHA256SUMS.

Our own code, MIT licence.
"""
import argparse
import hashlib
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(HERE)
M68K = os.path.join(WILLI, "tests", "m68k")
BOARD = os.path.join(WILLI, "board68k")         # the game and its drawn board
sys.path.insert(0, M68K)
import run  # noqa: E402  (the 68k test build's flags, core list and routine sets)

SHIFT = 0x12340                                 # the second link, for elf2prg --check
FLAGS = ["-m68030", "-msoft-float", "-DASM68K", "-DWILLI_PROFILE=1", "-DWILLI_SMALL=1", "-DWILLI_TT_KB=256",
         "-DWILLI_NET=0",                       # Willi II.4 light: the hand-set evaluation, no network in the program
         "-DWILLI_M68K_HZ=16000000ul"]


def sh(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("build.py: %s\n%s%s" % (" ".join(cmd), r.stdout, r.stderr))
    return r.stdout


def compile_all(cc, out, target):
    """The objects of one target, "falcon" or "m68k": engine, routines, game, library and what lies under them."""
    os.makedirs(out, exist_ok=True)
    falcon = target == "falcon"
    dirs = [os.path.join(WILLI, "c"), WILLI, BOARD, HERE if falcon else os.path.join(BOARD, "host")]
    c = [cc] + FLAGS + (["-DWILLI_SYS_EXTERN"] if falcon else []) + run.COMMON + ["-std=gnu89"] + ["-I" + d for d in dirs]
    lib = ["-fno-builtin", "-fno-tree-loop-distribute-patterns"]
    asm = [cc, "-m68030", "-Wa,--register-prefix-optional"]
    routines = os.path.join(WILLI, "m68k", run.TARGETS["68030"]["set"])
    jobs = [(asm, os.path.join(HERE, "tos.s") if falcon else os.path.join(M68K, "crt0.s")),
            (c + lib, os.path.join(M68K, "libc.c"))]
    jobs += [(c, os.path.join(WILLI, "c", name + ".c")) for name in run.CORE]
    jobs += [(c, os.path.join(BOARD, name + ".c")) for name in ("game", "view", "sys" if falcon else "screen_script")]
    if falcon:
        jobs += [(c, os.path.join(HERE, name + ".c")) for name in ("tos", "screen")]
    jobs += [(asm, os.path.join(routines, name)) for name in sorted(os.listdir(routines))
             if name != "net.s"]        # the network's routine: see WILLI_NET above
    objs = []
    for cmd, source in jobs:
        obj = os.path.join(out, os.path.basename(source) + ".o")
        sh(cmd + ["-c", source, "-o", obj])
        objs.append(obj)
    return objs


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--out", default=os.path.join(WILLI, "build-falcon"))
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    path = lambda name: os.path.join(out, name)
    objs = compile_all(a.cc, path("obj"), "falcon")

    link = [a.cc, "-m68030", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(HERE, "link.ld"),
            "-Wl,--emit-relocs,-N,--build-id=none,--no-warn-rwx-segments"]
    sh(link + ["-o", path("chess.elf")] + objs)
    sh(link + ["-Wl,--defsym=LINK_BASE=%#x" % SHIFT, "-o", path("chess-moved.elf")] + objs)
    for obj in objs:                            # each object's code alone, without the data that shares the text section
        code = sh([a.cc[:-3] + "objdump", "-d", "--section=.text", obj])
        found = re.findall(r"^ *[0-9a-f]+:\t[0-9a-f ]+\t(?:f[a-z]|p(?:move|test|flush|load)).*$", code, re.M)
        if found:
            raise SystemExit("build.py: %s has coprocessor instructions:\n%s" % (os.path.basename(obj), "\n".join(found[:5])))
    prg = path("CHESS.PRG")
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "elf2prg.py"), path("chess.elf"), prg, "--check",
              path("chess-moved.elf"), str(SHIFT)]).strip())
    sh([a.cc, "-m68030", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(M68K, "link.ld"),
        "-Wl,-N,--build-id=none,--no-warn-rwx-segments", "-o", path("chess-m68k.elf")]
       + compile_all(a.cc, path("obj-m68k"), "m68k"))

    for name, source in (("README.TXT", os.path.join(HERE, "README.TXT")), ("LICENSE.TXT", os.path.join(WILLI, "LICENSE"))):
        with open(source, "rb") as f, open(path(name), "wb") as g:
            g.write(f.read().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))
    disk = path("calcsim-chess-falcon.st")
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "mkst.py"), disk, "CHESS"]
             + ["%s=%s" % (n, path(n)) for n in ("CHESS.PRG", "README.TXT", "LICENSE.TXT")]).strip())

    sums = []
    for name in ("CHESS.PRG", "calcsim-chess-falcon.st", "chess-m68k.elf"):
        with open(path(name), "rb") as f:
            sums.append("%s  %s" % (hashlib.sha256(f.read()).hexdigest(), name))
    with open(path("SHA256SUMS"), "w") as f:
        f.write("\n".join(sums) + "\n")
    print("\n".join(sums))
    return 0


if __name__ == "__main__":
    sys.exit(main())
