#!/usr/bin/env python3
"""elf2x: a Human68k program (.X) from a 68000 ELF linked by x68000/link.ld.

  python3 tools/elf2x.py PROGRAM.elf OUT.X STACK [--check OTHER.elf SHIFT]

The ELF is a static link at address 0 with its relocations kept (ld --emit-relocs): text, read-only data and data,
then the BSS. Human68k loads an .X at any address and adds that address to each long its relocation table names.

The programming manuals of Sharp's C compiler PRO-68K 2.0 tell what an .X is for (Assembler Manual, 9.1) and in
which state Human68k starts it (Programmer's Manual, 7.1), and give no layout of the file. The layout below was read
off the 58 programs of the Human68k 3.02 disk that Sharp released for free use and study in 2000; for the 53 of them
that hold one program each it accounts for every byte. All numbers are big-endian:

   0  "HU"                          16  bytes of data            32  0 (three longs, debugging)
   2  0 (a word, the load mode)     20  bytes of BSS             44  0 (four longs)
   4  the address it is linked at   24  bytes of relocations     60  0 (a long, 0: one program in the file)
   8  the entry's address           28  bytes of symbols         64  text, data, relocations
  12  bytes of text

A relocation is the distance in bytes from the place before it (the first: from the program's start), as a word;
the word 1 announces a distance of 65536 or more in the long that follows.

STACK bytes are added to the BSS: Human68k hands the program the address of its end in A1, which is the top of
that stack (x68000/x68os.s).

--check: the same program linked once more SHIFT bytes higher. Every long that differs between the two links must
be one of the relocations, moved by SHIFT, and no other byte may differ. Our own code, MIT licence.
"""
import struct
import sys

import elf2hunk
from elf2hunk import R_68K_32, R_68K_NONE, R_68K_PC8, R_68K_PC16, R_68K_PC32, SHF_ALLOC, SHT_NOBITS, SHT_RELA


def image(elf, base):
    """The bytes from the link address on, and the bytes of the BSS behind them."""
    code, end = bytearray(), 0
    for s in sorted((s for s in elf.sections if s["flags"] & SHF_ALLOC and s["size"]), key=lambda s: s["addr"]):
        at = s["addr"] - base
        if s["type"] == SHT_NOBITS:
            end = max(end, at + s["size"])
            continue
        if end or at < len(code):
            raise SystemExit("elf2x: %s lies behind the BSS or over the section before it" % s["name"])
        code += bytes(at - len(code)) + elf.data[s["off"]:s["off"] + s["size"]]
    code += bytes(len(code) & 1)
    return code, max(0, end - len(code))


def relocations(elf, size):
    places = []
    for rs in elf.sections:
        if rs["type"] != SHT_RELA:
            continue
        target = elf.sections[rs["info"]]
        if not target["flags"] & SHF_ALLOC or target["type"] == SHT_NOBITS:
            continue
        for i in range(rs["size"] // 12):
            at, info, _ = struct.unpack_from(">IIi", elf.data, rs["off"] + 12 * i)
            kind = info & 0xFF
            if kind in (R_68K_NONE, R_68K_PC32, R_68K_PC16, R_68K_PC8):
                continue                # the program moves as one piece: distances within it stay
            if kind != R_68K_32 or at & 1 or at + 4 > size:
                raise SystemExit("elf2x: relocation type %d at %#x has no form in an .X" % (kind, at))
            places.append(at)
    if len(set(places)) != len(places):
        raise SystemExit("elf2x: a place relocated twice")
    return sorted(places)


def table(places):
    out, last = b"", 0
    for at in places:
        d = at - last
        out += struct.pack(">H", d) if d < 0x10000 else struct.pack(">HI", 1, d)
        last = at
    return out


def x_file(code, bss, places, entry):
    relocs = table(places)
    return struct.pack(">2sHIIIIIIIIII4II", b"HU", 0, 0, entry, len(code), 0, bss, len(relocs), 0, 0, 0, 0,
                       0, 0, 0, 0, 0) + bytes(code) + relocs


def load(blob, base):
    """The program as Human68k places it at an address (a second reading, for the tests): image, BSS, entry."""
    magic, _, link, entry, text, data, bss, rel = struct.unpack_from(">2sHIIIIII", blob, 0)
    if magic != b"HU" or len(blob) != 64 + text + data + rel:
        raise ValueError("not an .X of one program")
    code = bytearray(blob[64:64 + text + data])
    pos, at = 64 + text + data, 0
    while pos < len(blob):
        d, = struct.unpack_from(">H", blob, pos)
        pos += 2
        if d == 1:
            d, = struct.unpack_from(">I", blob, pos)
            pos += 4
        at += d
        v, = struct.unpack_from(">I", code, at)
        struct.pack_into(">I", code, at, v + base - link)
    return code, bss, entry + base - link


def main(argv):
    if len(argv) not in (4, 7) or (len(argv) == 7 and argv[4] != "--check"):
        raise SystemExit(__doc__.split("\n\n")[1])
    elf = elf2hunk.Elf(argv[1])
    code, bss = image(elf, 0)
    places = relocations(elf, len(code))
    bss += (bss & 1) + int(argv[3], 0)
    blob = x_file(code, bss, places, 0)
    if load(blob, 0) != (code, bss, 0):
        raise SystemExit("elf2x: the file does not read back as written")
    if len(argv) == 7:
        shift = int(argv[6], 0)
        other, _ = image(elf2hunk.Elf(argv[5]), shift)
        if load(blob, shift)[0] != other:
            raise SystemExit("elf2x --check: the second link is not the program moved by its relocations")
    with open(argv[2], "wb") as f:
        f.write(blob)
    print("elf2x: %s: %d bytes of program, %d of BSS and stack, %d relocations, file of %d bytes"
          % (argv[2], len(code), bss, len(places), len(blob)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
