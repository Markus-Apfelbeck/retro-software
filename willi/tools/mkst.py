#!/usr/bin/env python3
"""mkst: a 720 KB floppy of the Atari ST, TT and Falcon as an image (.ST), with files in its root directory.

  python3 tools/mkst.py OUT.ST LABEL NAME.EXT=FILE...

The boot sector's fields are those of the Atari Compendium (chapter 4, "Boot Sectors"): 80 tracks of two sides with
9 sectors of 512 bytes, the image in the order side 0, side 1 of each track; sector 0 with the disk's measures and no
start program (its words do not add up to $1234), two file allocation tables of 3 sectors from sector 1, the root
directory of 112 entries in sectors 7 to 13, the files from sector 14 on, two sectors a cluster.

The same files give the same bytes: every entry carries one fixed date. Our own code, MIT licence.
"""
import struct
import sys

SECTOR, SECTORS, FAT, FAT_SECTORS, ENTRIES, CLUSTER = 512, 1440, 1, 3, 112, 1024
ROOT = FAT + 2 * FAT_SECTORS
DATA = ROOT + ENTRIES * 32 // SECTOR
DATE, TIME = (2026 - 1980) << 9 | 12 << 5 | 24, 12 << 11


def entry(name, attribute, cluster, size):
    stem, _, ext = name.upper().partition(".")
    if not 0 < len(stem) <= 8 or len(ext) > 3 or not (stem + ext).replace("-", "").replace("_", "").isalnum():
        raise SystemExit("mkst: %s: a name of up to 8 and 3 letters and digits" % name)
    return struct.pack("<8s3sB10sHHHI", stem.encode().ljust(8), ext.encode().ljust(3), attribute, bytes(10),
                       TIME, DATE, cluster, size)


def image(label, files):
    disk = bytearray(SECTOR * SECTORS)
    disk[:30] = struct.pack("<2s6s3sHBHBHHBHHHH", bytes(2), bytes(6), b"\x26\x12\x24", SECTOR, CLUSTER // SECTOR, FAT, 2,
                            ENTRIES, SECTORS, 0xF9, FAT_SECTORS, 9, 2, 0)
    if sum(struct.unpack(">256H", disk[:SECTOR])) & 0xFFFF == 0x1234:
        raise SystemExit("mkst: the boot sector would be started")
    fat = [0xFF9, 0xFFF]
    root = struct.pack("<11sB10sHHHI", label.upper().encode().ljust(11), 8, bytes(10), TIME, DATE, 0, 0)
    for name, data in files:
        n = -(-len(data) // CLUSTER)
        first = len(fat)
        root += entry(name, 0x20, first if n else 0, len(data))
        at = DATA * SECTOR + (first - 2) * CLUSTER
        if at + len(data) > len(disk):
            raise SystemExit("mkst: the files do not fit")
        disk[at:at + len(data)] = data
        fat += [first + i + 1 for i in range(n - 1)] + [0xFFF] * (n > 0)
    if len(root) > ENTRIES * 32:
        raise SystemExit("mkst: more than 111 files")
    if len(fat) & 1:
        fat.append(0)
    packed = b"".join(struct.pack("<I", a | b << 12)[:3] for a, b in zip(fat[::2], fat[1::2]))
    for sector in (FAT, FAT + FAT_SECTORS):
        disk[sector * SECTOR:sector * SECTOR + len(packed)] = packed
    disk[ROOT * SECTOR:ROOT * SECTOR + len(root)] = root
    return bytes(disk)


def main(argv):
    if len(argv) < 4 or len(argv[2]) > 11:
        raise SystemExit(__doc__.split("\n\n")[1])
    files = []
    for a in argv[3:]:
        name, _, path = a.partition("=")
        with open(path, "rb") as f:
            files.append((name, f.read()))
    with open(argv[1], "wb") as f:
        f.write(image(argv[2], files))
    print("mkst: %s: %d files, %d bytes" % (argv[1], len(files), sum(len(d) for _, d in files)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
