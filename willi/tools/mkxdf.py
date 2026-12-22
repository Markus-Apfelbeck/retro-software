#!/usr/bin/env python3
"""mkxdf: a 1232 KB floppy of the X68000 as an image (.XDF), with files in its root directory.

  python3 tools/mkxdf.py OUT.XDF LABEL NAME.EXT=FILE...

The layout is that of the Programmer's Manual of Sharp's C compiler PRO-68K 2.0, appendix 2.1 (pages 699 to 704):
77 cylinders of two sides with 8 sectors of 1024 bytes, the image in the order side 0, side 1 of each cylinder;
sector 0 for a start program (none here: the disk holds data and does not start the machine), the first file
allocation table in sectors 1 and 2, its copy in 3 and 4, the root directory of 192 entries in 5 to 10, the files
from sector 11 on, one sector a cluster. The table has 12 bits an entry and starts with $FE $FF $FF.

The same files give the same bytes: every entry carries one fixed date. Our own code, MIT licence.
"""
import struct
import sys

SECTOR, SECTORS, FAT, ROOT, DATA = 1024, 1232, 1, 5, 11
DATE, TIME = (2026 - 1980) << 9 | 12 << 5 | 24, 12 << 11


def entry(name, attribute, cluster, size):
    stem, _, ext = name.upper().partition(".")
    if not 0 < len(stem) <= 8 or len(ext) > 3 or not (stem + ext).replace("-", "").replace("_", "").isalnum():
        raise SystemExit("mkxdf: %s: a name of up to 8 and 3 letters and digits" % name)
    return struct.pack("<8s3sB10sHHHI", stem.encode().ljust(8), ext.encode().ljust(3), attribute, bytes(10),
                       TIME, DATE, cluster, size)


def image(label, files):
    disk = bytearray(SECTOR * SECTORS)
    fat = [0xFFE, 0xFFF]
    root = struct.pack("<11sB10sHHHI", label.upper().encode().ljust(11), 8, bytes(10), TIME, DATE, 0, 0)
    for name, data in files:
        n = -(-len(data) // SECTOR)
        first = len(fat)
        root += entry(name, 0x20, first if n else 0, len(data))
        at = (DATA + first - 2) * SECTOR
        if at + len(data) > len(disk):
            raise SystemExit("mkxdf: the files do not fit")
        disk[at:at + len(data)] = data
        fat += [first + i + 1 for i in range(n - 1)] + [0xFFF] * (n > 0)
    if len(root) > (DATA - ROOT) * SECTOR:
        raise SystemExit("mkxdf: more than 191 files")
    if len(fat) & 1:
        fat.append(0)
    packed = b"".join(struct.pack("<I", a | b << 12)[:3] for a, b in zip(fat[::2], fat[1::2]))
    for sector in (FAT, FAT + 2):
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
    print("mkxdf: %s: %d files, %d bytes" % (argv[1], len(files), sum(len(d) for _, d in files)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
