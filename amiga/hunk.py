#!/usr/bin/env python3
"""Compile C or assembly sources to an AmigaDOS load file with one code hunk.

    hunk.py [--cpu -m68000] [--define NAME=VALUE] OUT SOURCE...

GNU tools have no output format for AmigaDOS, so the program is linked twice, at address 0 and at 0x100000. The long
words that differ by exactly that much are the ones the loader has to relocate; nothing else may differ.

Format: The AmigaDOS Manual, 3rd edition (Bantam, 1991), "Amiga Binary File Structure".
Needs gcc and binutils for m68k-linux-gnu. MIT licence, see ../LICENSE.
"""
import argparse
import os
import struct
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
FAR = 0x100000
HUNK_HEADER, HUNK_CODE, HUNK_RELOC32, HUNK_END = 0x3F3, 0x3E9, 0x3EC, 0x3F2


def longs(*values):
    return struct.pack(">%dI" % len(values), *values)


def linked(objects, base, folder):
    """The program's bytes when it stands at `base`."""
    elf, binary = os.path.join(folder, "elf"), os.path.join(folder, "bin")
    subprocess.run(["m68k-linux-gnu-ld", "-T", os.path.join(HERE, "hunk.ld"), "-e", "0", "--build-id=none",
                    "--no-warn-rwx-segments", "-Ttext=%#x" % base, "-o", elf, *objects], check=True)
    subprocess.run(["m68k-linux-gnu-objcopy", "-O", "binary", elf, binary], check=True)
    with open(binary, "rb") as f:
        return f.read()


def relocations(near, far):
    """The offsets of the long words that hold an address of the program itself."""
    if len(near) != len(far) or len(near) % 4:
        raise SystemExit("the two links differ in size")
    found, i = [], 0
    while i < len(near):
        if near[i:i + 2] == far[i:i + 2]:
            i += 2
            continue
        a, b = (struct.unpack_from(">I", image, i)[0] for image in (near, far))
        if b - a != FAR:
            raise SystemExit("unexpected difference at %#x" % i)
        found.append(i)
        i += 4
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--cpu", default="-m68000")
    parser.add_argument("out")
    parser.add_argument("sources", nargs="+")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        objects = []
        for n, source in enumerate(args.sources):
            objects.append(os.path.join(folder, "%d.o" % n))
            subprocess.run(["m68k-linux-gnu-gcc", args.cpu, "-O2", "-Wall", "-Wextra", "-ffreestanding", "-fno-builtin",
                            "-fno-pic", "-fomit-frame-pointer", "--param=min-pagesize=0", "-c", "-o", objects[-1], source], check=True)
        near, far = linked(objects, 0, folder), linked(objects, FAR, folder)
    where, size = relocations(near, far), len(near) // 4
    with open(args.out, "wb") as f:
        f.write(longs(HUNK_HEADER, 0, 1, 0, 0, size, HUNK_CODE, size) + near)
        if where:
            f.write(longs(HUNK_RELOC32, len(where), 0, *where, 0))
        f.write(longs(HUNK_END))
    print("%s: %d bytes, %d relocations" % (args.out, len(near), len(where)))


if __name__ == "__main__":
    main()
