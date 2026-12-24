#!/usr/bin/env python3
"""elf2prg: a GEMDOS program (.PRG, .TOS, .TTP) from a 68k ELF linked by falcon/link.ld.

  python3 tools/elf2prg.py PROGRAM.elf OUT [--check OTHER.elf SHIFT]

The file, as The Atari Compendium (S. Sanders, 1994, 2.9 to 2.11) and Atari's GEMDOS Reference Manual describe it: a
header of 28 bytes (the word 0x601A; the bytes of text, data, BSS and symbols; a reserved long; the flags; a word 0),
text and data, then the relocation list: the offset of the first long to which GEMDOS adds the program's address, and
one byte for each further one, its distance; 1 stands for 254 bytes without a relocation, 0 ends the list. No symbols.
The flags let GEMDOS clear the BSS only and use alternative memory for the program and its Malloc.

Every R_68K_32 relocation of text and data becomes an entry. References relative to the program counter need none, for
text, data and BSS stay together.

--check: the same program linked once more SHIFT bytes higher. Only the longs on the list may differ between the two
links, each by SHIFT: an independent check that the list is complete.

Our own code, MIT licence.
"""
import struct
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, __file__.rsplit("/", 1)[0] if "/" in __file__ else ".")
from elf2hunk import Elf, SHF_ALLOC, SHT_NOBITS, SHT_RELA, R_68K_NONE, R_68K_32, R_68K_PC32, R_68K_PC16, R_68K_PC8  # noqa: E402

FLAGS = 7                       # fast load, load into and allocate from alternative memory


def fail(text):
    raise SystemExit("elf2prg: " + text)


def image(elf, base):
    """Text, data and the size of the BSS; the sections must follow each other without a gap."""
    parts, at = {}, base
    for s in sorted((s for s in elf.sections if s["flags"] & SHF_ALLOC and s["size"]), key=lambda s: s["addr"]):
        if s["name"] not in (".text", ".data", ".bss") or s["addr"] != at:
            fail("%s at %#x, expected at %#x" % (s["name"], s["addr"], at))
        at += s["size"]
        parts[s["name"]] = s["size"] if s["type"] == SHT_NOBITS else elf.data[s["off"]:s["off"] + s["size"]]
    return parts[".text"], parts.get(".data", b""), parts.get(".bss", 0)


def relocations(elf, size):
    """The offsets of the longs that hold an address of the program."""
    found = set()
    for rs in elf.sections:
        if rs["type"] != SHT_RELA or not elf.sections[rs["info"]]["flags"] & SHF_ALLOC:
            continue
        for i in range(rs["size"] // 12):
            offset, info, _ = struct.unpack_from(">IIi", elf.data, rs["off"] + 12 * i)
            kind = info & 0xFF
            if kind in (R_68K_NONE, R_68K_PC32, R_68K_PC16, R_68K_PC8):
                continue
            if kind != R_68K_32 or offset & 1 or offset + 4 > size:
                fail("relocation type %d at %#x cannot be expressed" % (kind, offset))
            found.add(offset)
    return sorted(found)


def program(text, data, bss, relocs):
    out = struct.pack(">HIIIIIIH", 0x601A, len(text), len(data), bss, 0, 0, FLAGS, 0) + text + data
    if not relocs:
        return out + bytes(4)
    out += struct.pack(">I", relocs[0])
    for before, here in zip(relocs, relocs[1:]):
        gap = here - before
        out += b"\1" * ((gap - 2) // 254) + bytes([(gap - 2) % 254 + 2])
    return out + b"\0"


def load(blob, base):
    """The program as GEMDOS loads it at an address: the file read back by a separate path."""
    magic, text, data, _, symbols, _, _, _ = struct.unpack_from(">HIIIIIIH", blob)
    if magic != 0x601A or symbols:
        fail("the file does not read back")
    memory, at = bytearray(blob[28:28 + text + data]), 28 + text + data
    where, = struct.unpack_from(">I", blob, at)
    at += 4
    while where:
        struct.pack_into(">I", memory, where, struct.unpack_from(">I", memory, where)[0] + base)
        while blob[at] == 1:
            where += 254
            at += 1
        if blob[at] == 0:
            break
        where += blob[at]
        at += 1
    return bytes(memory)


def main(argv):
    if len(argv) not in (3, 6) or (len(argv) == 6 and argv[3] != "--check"):
        raise SystemExit(__doc__.split("\n\n")[1])
    elf = Elf(argv[1])
    text, data, bss = image(elf, 0)
    relocs = relocations(elf, len(text) + len(data))
    blob = program(text, data, bss, relocs)
    if load(blob, 0) != text + data:
        fail("the file does not read back as linked")
    if len(argv) == 6:
        shift = int(argv[5], 0)
        moved = image(Elf(argv[4]), shift)
        if load(blob, shift) != moved[0] + moved[1] or moved[2] != bss:
            fail("the second link differs from the relocated program")
    with open(argv[2], "wb") as f:
        f.write(blob)
    print("elf2prg: %s: text %d, data %d, BSS %d bytes, %d relocations, file %d bytes"
          % (argv[2], len(text), len(data), bss, len(relocs), len(blob)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
