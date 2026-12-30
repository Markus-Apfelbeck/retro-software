#!/usr/bin/env python3
"""build: CalcSim Chess Amiga 500 -- the AmigaDOS program and its bootable disk.

  python3 amiga/build.py [--cc m68k-linux-gnu-gcc] [--out DIR]

Builds, from the tree's engine and amiga/:

  DIR/willi.elf       the program as linked (code at 0, BSS at 0x800000, relocations kept)
  DIR/willi           the AmigaDOS executable (tools/elf2hunk.py; the relocations checked
                      against a second link with both hunks moved)
  DIR/calcsim-chess-a500.adf
                      an 880 KB OFS disk that boots Kickstart 1.3 into the game: c/willi and
                      s/startup-sequence ("willi board"), nothing else (tools/mkadf.py)
  DIR/willi-m68k.elf  the same program with tests/m68k's start-up code and system calls, for
                      tools/m68k-run's 68000 model (amiga/test.py)

The engine is built as run.py builds the 68000's 512 KB runs: the light profile (c/config.h's
default for a 68000 target), the 68000 routines alone (-DASM68K), GCC with
-fno-store-merging; the table is 256 KB (-DWILLI_TT_KB=256; tests/m68k/options.py), the size the A500's megabyte
leaves room for. The engine's clock is dos DateStamp() (amiga/amigaos.c), read as clocks at
7 MHz so that the test library's gettimeofday() serves it unchanged.

The products are reproducible: the same sources and compiler give the same bytes; their SHA-256
sums are printed and written to DIR/SHA256SUMS.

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
M68K = os.path.join(WILLI, "tests", "m68k")
sys.path.insert(0, M68K)
import run  # noqa: E402  (the 68k test build's flags, core list and routine set)

STARTUP = b"intro board\n"
BOOK = os.path.join(HERE, "willi.book")
CODE_SHIFT, BSS_SHIFT = 0x10000, 0x20000          # the second link, for elf2hunk --check
# a500.c's search options as constants (search.c, WILLI_FIXED_OPTIONS): think() stops if the two differ
OPTIONS = ".qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1"
ENGINE_FLAGS = ["-m68000", "-fno-store-merging", "-DASM68K"] + run.options.table() + [
                "-DWILLI_FIXED_OPTIONS=" + OPTIONS,
                # the network leaves the hand-set evaluation, and with it the pawn table, only the endings
                # of kings and pawns: 128 entries (4,864 bytes) instead of 1,024
                "-DWILLI_PAWN_ENTRIES=128",
                "-DWILLI_LATE_SUMS=1",            # and nothing of its sums in make_move()
                "-DWILLI_GAME_CLOCK=1"]           # a decided game gets a quarter of the level, every other one more than the level
# Each function in a section of its own, and the link leaves out what nothing calls (the C behind the assembly routines, the
# routines of the other configurations): memory for the rest of the machine.
SECTIONS = ["-ffunction-sections", "-fdata-sections"]


def sh(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("build.py: %s\n%s%s" % (" ".join(cmd), r.stdout, r.stderr))
    return r.stdout


def compile_all(cc, d, target):
    """The objects of one target ("amiga" or "m68k"): engine, routines, front end, library."""
    os.makedirs(d, exist_ok=True)
    amiga = target == "amiga"
    defs = ["-DWILLI_M68K_HZ=7000000ul"] + (["-DWILLI_AMIGA", "-DWILLI_SYS_EXTERN", "-DWILLI_CLOCK_EXTERN"] if amiga else [])
    cflags = [cc] + ENGINE_FLAGS + run.COMMON + SECTIONS + ["-std=gnu89", "-I" + os.path.join(WILLI, "c"), "-I" + WILLI,
                                                 "-I" + HERE] + defs
    jobs = []
    for name in run.CORE:
        jobs.append(cflags + ["-c", os.path.join(WILLI, "c", name + ".c"), "-o", os.path.join(d, name + ".o")])
    if not amiga:                   # the model has no files: the book is part of the program (book.c)
        cflags.append("-DWILLI_BOOK_LINKED")
        src = os.path.join(d, "book_data.s")
        with open(src, "w") as f:
            f.write("\t.section .rodata\n\t.even\n\t.globl\t_willi_book_data\n_willi_book_data:\n\t.incbin\t\"%s\"\n"
                    % BOOK)
        jobs.append([cc, "-m68000", "-c", src, "-o", os.path.join(d, "book_data.o")])
    small = cflags + ["-Os"]        # the front end by size: the memory belongs to the engine, and none of this runs while it thinks
    for name in ("a500", "book", "view", "gfx", "menu") + (("screen", "sound", "bare") if amiga else ("screen_script",)):
        jobs.append((cflags if name == "gfx" else small) + ["-c", os.path.join(HERE, name + ".c"), "-o", os.path.join(d, name + ".o")])
    jobs.append(small + ["-c", os.path.join(WILLI, "front", "front.c"), "-o", os.path.join(d, "front.o")])
    jobs.append([cc] + ENGINE_FLAGS[:2] + run.COMMON + defs + ["-fno-builtin", "-fno-tree-loop-distribute-patterns",
                                                               "-c", os.path.join(M68K, "libc.c"), "-o",
                                                               os.path.join(d, "libc.o")])
    if amiga:
        jobs.append(cflags + ["-c", os.path.join(HERE, "amigaos.c"), "-o", os.path.join(d, "amigaos.o")])
        jobs.append([cc, "-m68000", "-c", "-Wa,--register-prefix-optional", os.path.join(HERE, "amigaos.s"),
                     "-o", os.path.join(d, "start.o")])
    else:
        jobs.append([cc, "-m68000", "-c", "-Wa,--register-prefix-optional", os.path.join(M68K, "crt0.s"),
                     "-o", os.path.join(d, "start.o")])
    for path in run.routine_files("68000", ENGINE_FLAGS):
        s = os.path.basename(path)
        text = sh([sys.executable, "-I", "-B", os.path.join(WILLI, "m68k", "gen", "dnix2gas.py"), path])
        src = os.path.join(d, s)
        with open(src, "w") as f:
            f.write(text)
        jobs.append([cc, "-m68000", "-c", "-Wa,--register-prefix-optional", src, "-o", os.path.join(d, "asm_" + s[:-2] + ".o")])
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        list(pool.map(sh, jobs))
    objs = [os.path.join(d, "start.o")] + sorted(os.path.join(d, f) for f in os.listdir(d)
                                                 if f.endswith(".o") and f != "start.o")
    return objs


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--out", default=os.path.join(WILLI, "build-amiga"))
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)

    objs = compile_all(a.cc, os.path.join(out, "obj-amiga"), "amiga")
    elf, elf2 = os.path.join(out, "willi.elf"), os.path.join(out, "willi-moved.elf")
    link = [a.cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(HERE, "link.ld"),
            "-Wl,--gc-sections,--emit-relocs,-N,--build-id=none,--no-warn-rwx-segments"]
    sh(link + ["-o", elf] + objs)
    sh(link + ["-Wl,-Ttext=%#x,--defsym=BSS_SHIFT=%#x" % (CODE_SHIFT, BSS_SHIFT), "-o", elf2] + objs)
    hunk = os.path.join(out, "willi")
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "elf2hunk.py"), elf, hunk, "--check", elf2,
              str(CODE_SHIFT), str(BSS_SHIFT), "--chip", os.path.join(HERE, "sounds.raw"), "--chip-bss"]).strip())

    # the intro: a program of its own, which shows the title while it loads c/willi
    d = os.path.join(out, "obj-intro")
    os.makedirs(d, exist_ok=True)
    iobjs = [os.path.join(d, n + ".o") for n in ("start", "intro", "sound", "mulsi3", "bare")]
    for n, o in (("intro.s", iobjs[0]), ("mulsi3.s", iobjs[3])):
        sh([a.cc, "-m68000", "-c", "-Wa,--register-prefix-optional", os.path.join(HERE, n), "-o", o])
    for n, o in zip(("intro", "sound", "bare"), iobjs[1:3] + iobjs[4:]):
        sh([a.cc] + ENGINE_FLAGS[:2] + run.COMMON + ["-std=gnu89", "-Os", "-DTUNE_ONLY", "-I" + HERE, "-c", os.path.join(HERE, n + ".c"), "-o", o])
    ielf, ielf2, intro = (os.path.join(out, n) for n in ("intro.elf", "intro-moved.elf", "intro"))
    ilink = [os.path.join(HERE, "link-intro.ld") if x.endswith("link.ld") else x for x in link]
    sh(ilink + ["-o", ielf] + iobjs)
    sh(ilink + ["-Wl,-Ttext=%#x,--defsym=BSS_SHIFT=%#x" % (CODE_SHIFT, BSS_SHIFT), "-o", ielf2] + iobjs)
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "elf2hunk.py"), ielf, intro, "--check", ielf2,
              str(CODE_SHIFT), str(BSS_SHIFT), "--chip", os.path.join(HERE, "intro.raw")]).strip())

    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "packhunk.py"), hunk, hunk + ".pak"]).strip())

    # the boot block, which starts the intro itself on the AROS ROM
    bobjs = [os.path.join(d, "boot-%s.o" % n) for n in ("start", "boot")]
    sh([a.cc, "-m68000", "-c", "-Wa,--register-prefix-optional", os.path.join(HERE, "boot.s"), "-o", bobjs[0]])
    sh([a.cc] + ENGINE_FLAGS[:2] + run.COMMON + ["-std=gnu89", "-Os", "-mpcrel", "-fno-toplevel-reorder", "-c", os.path.join(HERE, "boot.c"), "-o", bobjs[1]])
    belf, boot = os.path.join(out, "boot.elf"), os.path.join(out, "boot.bin")
    sh([a.cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(HERE, "link-boot.ld"), "-Wl,-N,--build-id=none,--no-warn-rwx-segments",
        "-o", belf] + bobjs)
    sh([a.cc[:-3] + "objcopy", "-O", "binary", "-j", ".text", belf, boot])

    startup = os.path.join(out, "startup-sequence")
    with open(startup, "wb") as f:
        f.write(STARTUP)
    adf = os.path.join(out, "calcsim-chess-a500.adf")
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "mkadf.py"), "--boot=" + boot + ":c/intro,c/willi.pak,s/willi.book", adf, "CalcSim next test",
              "c/intro=" + intro, "c/willi.pak=" + hunk + ".pak", "c/willi=" + hunk, "s/startup-sequence=" + startup,
              "s/willi.book=" + BOOK]).strip())

    mobjs = compile_all(a.cc, os.path.join(out, "obj-m68k"), "m68k")
    melf = os.path.join(out, "willi-m68k.elf")
    sh([a.cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(M68K, "link.ld"),
        "-Wl,--gc-sections,-N,--build-id=none,--no-warn-rwx-segments", "-o", melf] + mobjs)

    sums = []
    for p in (hunk, adf, melf):
        with open(p, "rb") as f:
            sums.append("%s  %s" % (hashlib.sha256(f.read()).hexdigest(), os.path.basename(p)))
    with open(os.path.join(out, "SHA256SUMS"), "w") as f:
        f.write("\n".join(sums) + "\n")
    print("\n".join(sums))
    return 0


if __name__ == "__main__":
    sys.exit(main())
