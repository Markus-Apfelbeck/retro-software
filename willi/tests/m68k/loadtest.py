#!/usr/bin/env python3
"""loadtest: the Amiga disk's boot block and the intro's loader, with exec's calls answered by a test (loadtest.c).

  python3 tests/m68k/loadtest.py DISK [--cc m68k-linux-gnu-gcc] [--runner m68k-run] [--out DIR]

Our own code, MIT licence.
"""
import argparse
import os
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run  # noqa: E402  (the freestanding build's flags)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("disk")
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", default="m68k-run")
    ap.add_argument("--out", default="build")
    a = ap.parse_args()
    d = os.path.join(a.out, "loadtest")
    os.makedirs(d, exist_ok=True)
    disk = os.path.join(d, "disk.s")
    with open(disk, "w") as f:
        f.write("\t.data\n\t.balign 4\n\t.globl _test_disk\n_test_disk:\n\t.incbin \"%s\"\n" % os.path.abspath(a.disk))
    objs = []
    for src in (os.path.join(HERE, "crt0.s"), disk, os.path.join(HERE, "libc.c"), os.path.join(HERE, "loadtest.c")):
        objs.append(os.path.join(d, os.path.basename(src)[:-2] + ".o"))
        flags = ["-Wa,--register-prefix-optional"] if src == os.path.join(HERE, "crt0.s") else []
        if src.endswith(".c"):
            flags = run.COMMON + ["-std=gnu89", "-fno-builtin", "-fno-tree-loop-distribute-patterns"]
        run.sh([a.cc, "-m68000"] + flags + ["-c", src, "-o", objs[-1]])
    elf = os.path.join(d, "loadtest.elf")
    run.sh([a.cc, "-m68000", "-nostdlib", "-static", "-no-pie", "-T", os.path.join(HERE, "link.ld"),
            "-Wl,-N,--build-id=none,--no-warn-rwx-segments", "-o", elf] + objs)
    for part in ("boot", "intro"):
        r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "16", elf, part], capture_output=True, text=True)
        sys.stdout.write(r.stdout)
        if r.returncode != 0:
            sys.stderr.write(r.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
