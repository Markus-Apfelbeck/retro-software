#!/usr/bin/env python3
"""mkd88.py: build a bootable MZ-2500 floppy image (D88) around one program.

Usage: mkd88.py OUT.d88 PROGRAM.bin --name NAME [--exec ADDR] [--start RECORD]
                [--load-blocks B,B,...] [--run-map B0,..,B6] [--extra FILE@RECORD ...]

The MZ-2500's IPL boots a 3.5" 2DD disk (80 cylinders, 2 sides, 16 sectors of 256 bytes,
640 KB) from FD1. It reads the disk's record 0, the IPL record, into F000h, checks it, reads
the program into the blocks its load list names, sets the memory map its run map gives, and
jumps to the program. The IPL record as the disks of the period carry it (34 bootable
MZ-2500 images of the project's software accession of 11 Dec 2026) and as the IPL ROM uses it
(the project's own disassembly; docs/HISTORY.md, M-002, M-003):

    00h      file mode 01h (an object file)
    01h-06h  "IPLPRO", the signature the IPL compares (IPL 396Ah, six bytes)
    07h-11h  the name the IPL prints ("IPL is loading <name>"), ended by 0Dh
    14h-15h  the size in bytes
    16h-17h  the load address (0000h on the images; the load list decides)
    18h-19h  the execution address: the IPL's last act is JP (F018h) (IPL 3C28h)
    1Eh-1Fh  the program's first record
    20h-2Fh  the load list: the 8 KB blocks the program is read into, in order, ended by FFh
    30h-36h  the run map: the blocks of windows 0-6 when the program starts (IPL 3C19h writes
             MR0-MR6 from F030h-F036h; MR7 stays as the IPL had it)

Records. A record r lies on cylinder r // 32, sector r % 16 + 1, logical side (r // 16) % 2.
The MZ-2500's side select is inverted: logical side 0 is the disk's head 1 (M-003, measured:
the IPL reads its record 0 from the image's C0 H1 R1, the IPL record of every period disk,
and a program at record 32 is read from C1 H1, not C1 H0). The sector IDs carry the physical
head, as on the period disks.

Data. The MZ-2500 reads its MB8876 floppy controller through an inverting data bus, so every
byte lies inverted on the disk. This tool takes plain bytes and inverts them; the D88 holds the
bytes as the disk surface has them.

The D88 container (the common exchange format of Japanese 8-bit disk images): a 2B0h-byte
header (name, write protect at 1Ah, media 10h = 2DD at 1Bh, the file size at 1Ch, 164 track
offsets at 20h, track = cylinder * 2 + head), then each track's sectors, each with a 16-byte
header (C, H, R, N, the sector count, density 00h = MFM, deleted mark, status, size).

The output is a pure function of the inputs: same program, same image, byte for byte.
"""

import argparse
import struct
import sys

CYLS, HEADS, SECTORS, SECSIZE = 80, 2, 16, 256
RECORDS = CYLS * HEADS * SECTORS          # 2,560 records = 640 KB
IPL_RECORD = 0
FILL = 0x00                               # an unused record holds zeros (FFh on the surface)


def record_chs(r):
    """The (cylinder, physical head, sector) of record r (the side select is inverted)."""
    return r // (HEADS * SECTORS), 1 - (r // SECTORS) % HEADS, r % SECTORS + 1


def ipl_record(name, size, exec_, start, load_blocks, run_map):
    """The 256-byte IPL record (plain bytes, before inversion)."""
    rec = bytearray(SECSIZE)
    rec[0] = 0x01
    rec[1:7] = b"IPLPRO"
    label = name.encode("ascii")
    if len(label) > 10:                   # 07h-11h: the name and its 0Dh
        sys.exit("name too long (10 characters at most)")
    rec[7:7 + len(label)] = label
    rec[7 + len(label)] = 0x0D
    # The IPL reads every block of the load list whatever the size says (M-003: a 101-byte program was read as
    # seven blocks), so a program over 64 KB states FFFFh.
    struct.pack_into("<HHH", rec, 0x14, min(size, 0xFFFF), 0x0000, exec_)
    struct.pack_into("<H", rec, 0x1E, start)
    if not 1 <= len(load_blocks) <= 15:
        sys.exit("the load list holds 1 to 15 blocks")
    rec[0x20:0x20 + len(load_blocks) + 1] = bytes(load_blocks) + b"\xff"
    if len(run_map) != 7:
        sys.exit("the run map names the blocks of windows 0-6: seven blocks")
    rec[0x30:0x37] = bytes(run_map)
    return bytes(rec)


def d88(records, label):
    """The D88 image of a full 2DD disk; records maps record number -> 256 plain bytes."""
    by_place = {}
    for r, data in records.items():
        by_place[record_chs(r)] = data
    tracks = []
    for t in range(CYLS * HEADS):
        c, h = t // HEADS, t % HEADS
        body = bytearray()
        for s in range(1, SECTORS + 1):
            data = by_place.get((c, h, s), bytes([FILL]) * SECSIZE)
            body += struct.pack("<BBBBHBBB5xH", c, h, s, 1, SECTORS, 0x00, 0x00, 0x00, SECSIZE)
            body += bytes(0xFF ^ b for b in data)
        tracks.append(bytes(body))
    header = bytearray(0x2B0)
    header[0:len(label)] = label.encode("ascii")[:16]
    header[0x1A] = 0x00                   # not write-protected
    header[0x1B] = 0x10                   # 2DD
    offset = 0x2B0
    for t, body in enumerate(tracks):
        struct.pack_into("<I", header, 0x20 + 4 * t, offset)
        offset += len(body)
    struct.pack_into("<I", header, 0x1C, offset)
    return bytes(header) + b"".join(tracks)


def blocks(text):
    return [int(x, 16) for x in text.split(",")]


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("out")
    ap.add_argument("program")
    ap.add_argument("--name", required=True)
    ap.add_argument("--exec", dest="exec_", type=lambda s: int(s, 0), default=0x0000)
    ap.add_argument("--start", type=int, default=32, help="the program's first record (default 32: cylinder 1)")
    ap.add_argument("--load-blocks", default="0e,02,03,04,05,06,07",
                    help="the blocks the program is read into, in hex (default 0e,02,03,04,05,06,07: 56 KB)")
    ap.add_argument("--run-map", default="0e,02,03,04,05,06,07",
                    help="the blocks of windows 0-6 at the start, in hex (default: the load list, so that the "
                         "program's byte 0 is at 0000h)")
    ap.add_argument("--extra", action="append", default=[], help="FILE@RECORD: raw data placed from that record")
    a = ap.parse_args()

    prog = open(a.program, "rb").read()
    load_blocks = blocks(a.load_blocks)
    if len(prog) > 0x2000 * len(load_blocks):
        sys.exit(f"{len(prog)} bytes do not fit {len(load_blocks)} blocks")
    records = {IPL_RECORD: ipl_record(a.name, len(prog), a.exec_, a.start, load_blocks, blocks(a.run_map))}

    def place(data, first):
        n = (len(data) + SECSIZE - 1) // SECSIZE
        if first <= IPL_RECORD < first + n or first + n > RECORDS:
            sys.exit(f"records {first}..{first + n - 1} collide with the IPL record or the disk's end")
        for i in range(n):
            if first + i in records:
                sys.exit(f"record {first + i} used twice")
            records[first + i] = data[i * SECSIZE:(i + 1) * SECSIZE].ljust(SECSIZE, b"\0")

    place(prog, a.start)
    for spec in a.extra:
        f, r = spec.rsplit("@", 1)
        place(open(f, "rb").read(), int(r, 0))
    img = d88(records, a.name)
    open(a.out, "wb").write(img)
    c, h, s = record_chs(a.start)
    print(f"{a.out}: {len(img)} bytes; {a.name}: {len(prog)} bytes from record {a.start} (C{c} H{h} R{s}), "
          f"exec {a.exec_:04X}h, load {a.load_blocks}, run map {a.run_map}")


if __name__ == "__main__":
    main()
