#!/usr/bin/env python3
"""elf2hunk: an AmigaDOS executable (hunk file) from a 68000 ELF linked by amiga/link.ld.

  python3 tools/elf2hunk.py PROGRAM.elf OUT [--check OTHER.elf CODE_SHIFT BSS_SHIFT] [--chip FILE] [--chip-bss]

The ELF is a static link with its relocations kept (ld --emit-relocs), the code (text, read-only
data, data) at address 0 and the BSS in one or more parts, part k (from 1) in the BSS_STEP bytes
from BSS_BASE + (k - 1) * BSS_STEP (amiga/link.ld). The hunk file has a code hunk and one hunk for
each part of the BSS, the form AmigaDOS's LoadSeg() reads (The AmigaDOS Manual, 3rd ed., Bantam 1991,
"The Amiga Binary File Structure"):

  HUNK_HEADER (0x3F3)   no resident libraries; table size n, hunks 0 to n - 1; their sizes in longs
  HUNK_CODE   (0x3E9)   hunk 0: the code image, padded to a long
  HUNK_RELOC32 (0x3EC)  for each target hunk: the count, the hunk, the offsets of the longs in
                        hunk 0 to which LoadSeg adds that hunk's address; a zero count ends it
  HUNK_END    (0x3F2)
  HUNK_BSS    (0x3EB)   hunk k: its size in longs
  HUNK_END              and so on for each part
A part with contents and no relocations (the network's second table with 96 sums) is a HUNK_DATA instead of a HUNK_BSS.

Every R_68K_32 relocation of the code becomes a RELOC32 entry. Its long holds the target's
address as linked; an address in [0, code size] is hunk 0's and stays, one in [base of
part k, that base + its size] is hunk k's and becomes its offset there. Program-counter-relative
relocations need no entry, but one that reaches from the code into the BSS cannot be loaded
(the hunks lie wherever LoadSeg puts them) and is an error, as is any other kind.

--chip: one hunk more, the last, HUNK_DATA (0x3EA) with the chip-memory bit in its size, holds the bytes of FILE: what the
custom chips have to reach comes from the disk straight to its place. No relocation points there; the
program finds it by the segment list, which LoadSeg() links through the long before each hunk.
--chip-bss: the last part of the BSS without contents has the chip-memory bit too: where the parts lie decides which free block is the largest.

--check: the same program linked once more with the code CODE_SHIFT bytes and part k of the
BSS k * BSS_SHIFT bytes higher (amiga/build.py links both). Every long that differs between the two links must be
a relocation entry found here, shifted by its own hunk's amount, and no other byte may differ:
an independent check that the relocation list is complete and assigns each long the right hunk.

Our own code, MIT licence.
"""
import struct
import sys

BSS_BASE, BSS_STEP = 0x800000, 0x100000
HUNK_HEADER, HUNK_CODE, HUNK_BSS, HUNK_RELOC32, HUNK_END = 0x3F3, 0x3E9, 0x3EB, 0x3EC, 0x3F2
HUNK_DATA, HUNKF_CHIP = 0x3EA, 0x40000000
SHT_PROGBITS, SHT_SYMTAB, SHT_RELA, SHT_NOBITS = 1, 2, 4, 8
SHF_ALLOC = 2
R_68K_NONE, R_68K_32, R_68K_PC32, R_68K_PC16, R_68K_PC8 = 0, 1, 4, 5, 6


class Elf:
    """The sections of a 32-bit big-endian m68k ELF file."""

    def __init__(self, path):
        with open(path, "rb") as f:
            self.data = d = f.read()
        if d[:4] != b"\x7fELF" or d[4] != 1 or d[5] != 2:
            raise SystemExit("elf2hunk: %s: not a 32-bit big-endian ELF file" % path)
        machine = struct.unpack_from(">H", d, 18)[0]
        if machine != 4:
            raise SystemExit("elf2hunk: %s: not an m68k ELF file (machine %d)" % (path, machine))
        shoff, = struct.unpack_from(">I", d, 32)
        shentsize, shnum, shstrndx = struct.unpack_from(">HHH", d, 46)
        self.sections = []
        for i in range(shnum):
            name, typ, flags, addr, off, size, link, info, align, entsize = \
                struct.unpack_from(">10I", d, shoff + i * shentsize)
            self.sections.append(dict(name=name, type=typ, flags=flags, addr=addr, off=off, size=size,
                                      link=link, info=info, entsize=entsize))
        strtab = self.sections[shstrndx]
        for s in self.sections:
            o = strtab["off"] + s["name"]
            s["name"] = d[o:d.index(b"\0", o)].decode()

    def symbols(self, symtab):
        s = self.sections[symtab]
        return [struct.unpack_from(">IIIBBH", self.data, s["off"] + i * 16) for i in range(s["size"] // 16)]


def image(elf):
    """The code image (from address 0), the sizes of the BSS's parts, and the contents of those that have any, from the allocated sections."""
    code, bss, data = bytearray(), {}, {}
    for s in sorted((s for s in elf.sections if s["flags"] & SHF_ALLOC and s["size"]), key=lambda s: s["addr"]):
        if s["type"] == SHT_NOBITS or s["addr"] >= BSS_BASE:
            if s["addr"] < BSS_BASE:
                raise SystemExit("elf2hunk: %s (no bits) lies below the BSS base" % s["name"])
            k, off = divmod(s["addr"] - BSS_BASE, BSS_STEP)
            if off + s["size"] > BSS_STEP:
                raise SystemExit("elf2hunk: %s does not fit its part of the BSS range" % s["name"])
            if s["type"] != SHT_NOBITS and (off or k in bss) or k in data:
                raise SystemExit("elf2hunk: %s: contents share a part of the BSS range" % s["name"])
            bss[k] = max(bss.get(k, 0), off + s["size"])
            if s["type"] != SHT_NOBITS:
                data[k] = bytes(elf.data[s["off"]:s["off"] + s["size"]]) + bytes(-s["size"] % 4)
            continue
        if s["addr"] < len(code):
            raise SystemExit("elf2hunk: %s overlaps the section before it" % s["name"])
        code += bytes(s["addr"] - len(code))
        code += elf.data[s["off"]:s["off"] + s["size"]]
    code += bytes(-len(code) % 4)
    if sorted(bss) != list(range(len(bss))):
        raise SystemExit("elf2hunk: a part of the BSS is missing")
    return code, [bss[k] for k in range(len(bss))], data


def bss_base(hunk):
    """The linked address of hunk `hunk`, a part of the BSS (1, 2, ...)."""
    return BSS_BASE + (hunk - 1) * BSS_STEP


def relocations(elf, code, bss, data):
    """{offset in the code: target hunk}, with the code's longs rewritten to hunk offsets."""
    relocs = {}
    for rs in elf.sections:
        if rs["type"] != SHT_RELA:
            continue
        target = elf.sections[rs["info"]]
        if not (target["flags"] & SHF_ALLOC) or target["type"] == SHT_NOBITS:
            continue                    # relocations of debugging sections or of the BSS (none)
        syms = elf.symbols(rs["link"])
        for i in range(rs["size"] // 12):
            r_offset, r_info, r_addend = struct.unpack_from(">IIi", elf.data, rs["off"] + i * 12)
            kind, sym = r_info & 0xFF, r_info >> 8
            if not target["addr"] <= r_offset < target["addr"] + target["size"]:
                raise SystemExit("elf2hunk: relocation at %#x outside %s" % (r_offset, target["name"]))
            if r_offset >= BSS_BASE:
                raise SystemExit("elf2hunk: a relocation at %#x, in a part of the BSS range with contents" % r_offset)
            if kind == R_68K_NONE:
                continue
            if kind in (R_68K_PC32, R_68K_PC16, R_68K_PC8):
                dest = (syms[sym][1] + r_addend) & 0xFFFFFFFF
                if not 0 <= dest <= len(code):
                    raise SystemExit("elf2hunk: a PC-relative reference at %#x reaches %#x, outside the code hunk"
                                     % (r_offset, dest))
                continue
            if kind != R_68K_32:
                raise SystemExit("elf2hunk: relocation type %d at %#x cannot be expressed as a hunk relocation"
                                 % (kind, r_offset))
            if r_offset & 1:
                raise SystemExit("elf2hunk: a 32-bit relocation at the odd address %#x" % r_offset)
            v, = struct.unpack_from(">I", code, r_offset)
            hunk = (v - BSS_BASE) // BSS_STEP + 1
            if v <= len(code):
                relocs[r_offset] = 0
            elif 1 <= hunk <= len(bss) and v - bss_base(hunk) <= bss[hunk - 1]:
                relocs[r_offset] = hunk
                struct.pack_into(">I", code, r_offset, v - bss_base(hunk))
            else:
                raise SystemExit("elf2hunk: the long at %#x (%#x) points into no hunk" % (r_offset, v))
    return relocs


def hunk_file(code, bss, relocs, chip=b"", bss_flag=0, data={}):
    longs = lambda *v: struct.pack(">%dI" % len(v), *v)
    last = max(i for i in range(len(bss)) if i not in data)
    more = [len(chip) // 4 | HUNKF_CHIP] if chip else []
    out = longs(HUNK_HEADER, 0, 1 + len(bss) + len(more), 0, len(bss) + len(more), len(code) // 4,
                *((n + 3) // 4 | (bss_flag if i == last else 0) for i, n in enumerate(bss)), *more)
    out += longs(HUNK_CODE, len(code) // 4) + bytes(code)
    if relocs:
        out += longs(HUNK_RELOC32)
        for hunk in range(1 + len(bss)):
            offs = sorted(o for o, h in relocs.items() if h == hunk)
            if offs:
                out += longs(len(offs), hunk, *offs)
        out += longs(0)
    out += longs(HUNK_END)
    for i, n in enumerate(bss):
        out += longs(HUNK_DATA, len(data[i]) // 4) + data[i] + longs(HUNK_END) if i in data else longs(HUNK_BSS, (n + 3) // 4, HUNK_END)
    if chip:
        out += longs(HUNK_DATA, len(chip) // 4) + chip + longs(HUNK_END)
    return out


def read_hunks(blob):
    """The hunks of a hunk file as written here: ([code bytes, BSS size ...], {(hunk, offset): hunk})
    (for the tests: a second reading by a separate path)."""
    pos = 0

    def take():
        nonlocal pos
        v, = struct.unpack_from(">I", blob, pos)
        pos += 4
        return v
    if take() != HUNK_HEADER or take() != 0:
        raise ValueError("not a hunk file without resident libraries")
    n, first, last = take(), take(), take()
    sizes = [take() & 0x3FFFFFFF for _ in range(last - first + 1)]
    hunks, relocs, i = [], {}, 0
    while pos < len(blob):
        t = take() & 0x3FFFFFFF
        if t in (HUNK_CODE, HUNK_DATA):
            k = take()
            hunks.append(bytes(blob[pos:pos + 4 * k]))
            pos += 4 * k
        elif t == HUNK_BSS:
            hunks.append(4 * take())
        elif t == HUNK_RELOC32:
            while True:
                c = take()
                if c == 0:
                    break
                h = take()
                for _ in range(c):
                    relocs[(i, take())] = h
        elif t == HUNK_END:
            i += 1
        else:
            raise ValueError("unknown hunk type %#x" % t)
    if [len(h) // 4 if isinstance(h, bytes) else h // 4 for h in hunks] != sizes:
        raise ValueError("the header's sizes differ from the hunks'")
    return hunks, relocs


def check(code, relocs, data, other_path, code_shift, bss_shift):
    """The second link against the first: see the module's description."""
    other = Elf(other_path)
    there = [bytes(other.data[s["off"]:s["off"] + s["size"]]) for s in other.sections if s["flags"] & SHF_ALLOC and s["size"] and s["type"] != SHT_NOBITS and s["addr"] >= BSS_BASE]
    if len(there) != len(data) or any(d[:len(t)] != t for d, t in zip(data.values(), there)):
        raise SystemExit("elf2hunk --check: the parts with contents differ")
    o_code = bytearray()
    for s in sorted((s for s in other.sections if s["flags"] & SHF_ALLOC and s["size"]
                     and s["type"] != SHT_NOBITS and s["addr"] < BSS_BASE), key=lambda s: s["addr"]):
        o_code += bytes(s["addr"] - code_shift - len(o_code))
        o_code += other.data[s["off"]:s["off"] + s["size"]]
    o_code += bytes(-len(o_code) % 4)
    if len(o_code) != len(code):
        raise SystemExit("elf2hunk --check: the two links' code differs in size")
    expect = bytearray(code)
    for off, hunk in relocs.items():
        v, = struct.unpack_from(">I", expect, off)
        struct.pack_into(">I", expect, off, v + (code_shift if hunk == 0 else bss_base(hunk) + hunk * bss_shift))
    if expect != o_code:
        first = next(i for i in range(len(o_code)) if expect[i] != o_code[i])
        raise SystemExit("elf2hunk --check: the second link differs at %#x from the relocations' prediction" % first)


def main(argv):
    chip, bss_flag = b"", 0
    if argv[-1] == "--chip-bss":
        bss_flag, argv = HUNKF_CHIP, argv[:-1]
    if len(argv) > 2 and argv[-2] == "--chip":
        with open(argv[-1], "rb") as f:
            chip = f.read()
        chip += bytes(-len(chip) % 4)
        argv = argv[:-2]
    if len(argv) not in (3, 7) or (len(argv) == 7 and argv[3] != "--check"):
        raise SystemExit(__doc__.split("\n\n")[1])
    elf = Elf(argv[1])
    code, bss, data = image(elf)
    relocs = relocations(elf, code, bss, data)
    if len(argv) == 7:
        check(code, relocs, data, argv[4], int(argv[5], 0), int(argv[6], 0))
    blob = hunk_file(code, bss, relocs, chip, bss_flag, data)
    hunks, back = read_hunks(blob)
    if hunks[0] != bytes(code) or hunks[1 + len(bss):] != ([chip] if chip else []) or back != {(0, o): h for o, h in relocs.items()} \
            or any(hunks[1 + i] != d for i, d in data.items()):
        raise SystemExit("elf2hunk: the file does not read back as written")
    with open(argv[2], "wb") as f:
        f.write(blob)
    print("elf2hunk: %s: code %d bytes, BSS %s bytes, chip %d bytes, %d relocations (%d to the code, %d to the BSS), file %d bytes"
          % (argv[2], len(code), " + ".join("%d%s" % (n, " (with contents)" * (i in data)) for i, n in enumerate(bss)), len(chip), len(relocs), sum(1 for h in relocs.values() if h == 0),
             sum(1 for h in relocs.values() if h), len(blob)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
