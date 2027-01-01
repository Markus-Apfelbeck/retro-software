#!/usr/bin/env python3
"""build: Willi for AmigaOS without a screen, a UCI program for a shell or another program (headless/amiga.c).

  python3 headless/build.py [--cc m68k-linux-gnu-gcc] [--out DIR] [--only 000,020,040]

  DIR/Willi       68020 and 68030    DIR/Willi_040   68040 and 68060    DIR/Willi_000   68000, the A500 program's engine
  DIR/model-NNN.elf                  the same engine objects for tools/m68k-run (headless/test.py)

The engine is that of the disk (amiga/build.py: its options, its network, its routines); the files for the later processors begin with a
table of 1 MB and are the same program under two names, which is how other programs look for them. No program holds an instruction of a floating-point unit: the build looks. The files are reproducible.

Our own code, MIT licence.
"""
import argparse
import concurrent.futures
import hashlib
import importlib.util
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(HERE)
_spec = importlib.util.spec_from_file_location("disk_build", os.path.join(WILLI, "amiga", "build.py"))
disk = importlib.util.module_from_spec(_spec)   # amiga/build.py: the engine's flags, and tests/m68k/run.py behind it
_spec.loader.exec_module(disk)
run, sh = disk.run, disk.sh

# Every file has the A500's routines, the whole search and the network in assembly. The sets for the later processors know a network of 64 sums
# at the most (m68k/gen/net020.py); with 96 its work falls to the C, which takes a third more clocks on the model of a 68040 and more than twice as
# many on those of a 68020 and a 68030.
A500 = disk.ENGINE_FLAGS[1:]
A500_1MB = ["-DWILLI_TT_KB=1024" if f.startswith("-DWILLI_TT_KB") else f for f in A500]
MACHINES = {    # name: the file, the compiler's processor, the assembler's, the engine's flags, the routine set
    "000": ("Willi_000", ["-m68000"], "-m68000", A500, "68000"),
    "020": ("Willi", ["-m68000"], "-m68000", A500_1MB, "68000"),
    "040": ("Willi_040", ["-m68000"], "-m68000", A500_1MB, "68000"),
}
AMIGA = ["-DWILLI_AMIGA", "-DWILLI_SYS_EXTERN", "-DWILLI_CLOCK_EXTERN"]
STRICT = ["-Wall", "-Wextra", "-Werror", "-Wno-unused-function"]


def build(cc, out, machine):
    name, cpu, asm_cpu, engine, which = MACHINES[machine]
    d = os.path.join(out, "obj-" + machine)
    os.makedirs(d, exist_ok=True)
    run.options.write(d)                # a500_options.h
    base = [cc] + cpu + run.COMMON + disk.SECTIONS + ["-DWILLI_M68K_HZ=7000000ul"]
    c = base + engine + ["-DWILLI_READS_WHILE_THINKING", '-DUCI_NAME="%s"' % engine_name(), "-std=gnu89"] + [
        "-I" + p for p in (os.path.join(WILLI, "c"), WILLI, os.path.join(WILLI, "uci"), d)]
    jobs, objs = [], []

    def add(cmd, src, o, *lists):
        o = os.path.join(d, o)
        jobs.append(cmd + ["-c", src, "-o", o])
        for x in lists:
            x.append(o)

    amiga, model = [], []
    asm = [cc, asm_cpu, "-Wa,--register-prefix-optional"]
    add([cc, "-m68000", "-Wa,--register-prefix-optional"], os.path.join(WILLI, "amiga", "amigaos.s"), "start.o", amiga)
    add([cc, "-m68000", "-Wa,--register-prefix-optional"], os.path.join(run.HERE, "crt0.s"), "crt0.o", model)
    for n in run.CORE:
        add(c, os.path.join(WILLI, "c", n + ".c"), n + ".o", amiga, model)
    add(c, os.path.join(WILLI, "uci", "uci.c"), "uci.o", amiga, model)
    add(c + AMIGA + STRICT, os.path.join(HERE, "amiga.c"), "amiga.o", amiga)
    add(c + AMIGA + ["-Damiga_write=headless_write"], os.path.join(WILLI, "amiga", "amigaos.c"), "amigaos.o", amiga)
    add(c + STRICT, os.path.join(HERE, "model.c"), "model.o", model)
    lib = base + ["-fno-builtin", "-fno-tree-loop-distribute-patterns"]
    add(lib + AMIGA, os.path.join(run.HERE, "libc.c"), "libc-amiga.o", amiga)
    add(lib, os.path.join(run.HERE, "libc.c"), "libc-model.o", model)
    for path in run.routine_files(which, engine):
        s = os.path.basename(path)
        if which == "68000":
            text = sh([sys.executable, "-I", "-B", os.path.join(WILLI, "m68k", "gen", "dnix2gas.py"), path])
            path = os.path.join(d, s)
            with open(path, "w") as f:
                f.write(text)
        add(asm, path, "asm_" + s[:-2] + ".o", amiga, model)
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        list(pool.map(sh, jobs))

    ld = [cc] + cpu[:1] + ["-nostdlib", "-static", "-no-pie"]
    keep = "-Wl,--gc-sections,--emit-relocs,-N,--build-id=none,--no-warn-rwx-segments"
    elf, moved = os.path.join(d, name + ".elf"), os.path.join(d, name + "-moved.elf")
    script = ["-T", os.path.join(WILLI, "amiga", "link.ld")]
    sh(ld + script + [keep, "-o", elf] + amiga)
    sh(ld + script + [keep, "-Wl,-Ttext=%#x,--defsym=BSS_SHIFT=%#x" % (disk.CODE_SHIFT, disk.BSS_SHIFT), "-o", moved] + amiga)
    program = os.path.join(out, name)
    print(sh([sys.executable, "-I", "-B", os.path.join(WILLI, "tools", "elf2hunk.py"), elf, program, "--check", moved,
              str(disk.CODE_SHIFT), str(disk.BSS_SHIFT)]).strip())
    model_elf = os.path.join(out, "model-%s.elf" % machine)
    sh(ld + ["-T", os.path.join(run.HERE, "link.ld"), "-Wl,--gc-sections,-N,--build-id=none,--no-warn-rwx-segments", "-o", model_elf] + model)
    code = sh([re.sub("gcc$", "objdump", cc), "-d", "--no-show-raw-insn", "-j", ".text", elf])
    fpu = re.findall(r"^ *[0-9a-f]+:\t(f[a-z]+)", code, re.M)
    if fpu:
        raise SystemExit("build.py: %s: %d instructions of a floating-point unit: %s" % (name, len(fpu), sorted(set(fpu))))
    return program


def engine_name():
    with open(os.path.join(WILLI, "amiga", "version.h")) as f:
        return re.search(r'#define ENGINE "(.*)"', f.read()).group(1)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--out", default=os.path.join(WILLI, "build-headless"))
    ap.add_argument("--only", default=",".join(MACHINES))
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)
    sums = []
    for machine in sorted(a.only.split(","), key=lambda m: MACHINES[m][0]):
        with open(build(a.cc, out, machine), "rb") as f:
            sums.append("%s  %s" % (hashlib.sha256(f.read()).hexdigest(), MACHINES[machine][0]))
    with open(os.path.join(out, "SHA256SUMS"), "w") as f:
        f.write("\n".join(sums) + "\n")
    print("\n".join(sums))
    return 0


if __name__ == "__main__":
    sys.exit(main())
