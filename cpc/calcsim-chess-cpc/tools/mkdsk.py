#!/usr/bin/env python3
"""mkdsk.py OUT.dsk NAME.EXT:FILE[:LOAD:ENTRY] ...   (hex addresses, e.g. CHESS.BIN:chess.bin:4000:4000)

Writes a CPC data-format disk (40 tracks, one side, 9 sectors C1h-C9h, 178 KB) with the files. A file with LOAD and
ENTRY gets the 128-byte AMSDOS header of a binary, so RUN"NAME loads and starts it; without them it is written as it is.
"""
import sys

ORDER = [0xC1, 0xC6, 0xC2, 0xC7, 0xC3, 0xC8, 0xC4, 0xC9, 0xC5]

def header(name, ext, data, load, entry):
    h = bytearray(128)
    h[1:12] = name + ext
    h[18] = 2                                        # a binary
    h[21:23] = load.to_bytes(2, 'little')
    h[24:26] = len(data).to_bytes(2, 'little')
    h[26:28] = entry.to_bytes(2, 'little')
    h[64:67] = len(data).to_bytes(3, 'little')
    h[67:69] = sum(h[:67]).to_bytes(2, 'little')
    return bytes(h) + data

out, *files = sys.argv[1:]
image = bytearray(b'\xe5' * (180 * 1024))
entries, block = [], 2                               # blocks of 1 KB; 0 and 1 are the directory
for spec in files:
    target, path, *addr = spec.split(':')
    name, _, ext = target.upper().partition('.')
    name, ext = name.encode().ljust(8), ext.encode().ljust(3)
    assert len(name) == 8 and len(ext) == 3, target
    data = open(path, 'rb').read()
    if addr:
        data = header(name, ext, data, *(int(a, 16) for a in addr))
    blocks = -(-len(data) // 1024)
    assert block + blocks <= 180, 'the disk is full'
    image[block * 1024:block * 1024 + len(data)] = data
    records = -(-len(data) // 128)
    for x in range(max(1, -(-blocks // 16))):
        used = range(block + 16 * x, min(block + 16 * x + 16, block + blocks))
        entries.append(bytes([0]) + name + ext + bytes([x, 0, 0, min(128, records - 128 * x)]) + bytes(used).ljust(16, b'\0'))
    block += blocks
assert len(entries) <= 64
image[:32 * len(entries)] = b''.join(entries)

dsk = bytearray(256)
dsk[:34] = b'EXTENDED CPC DSK File\r\nDisk-Info\r\n'
dsk[0x30], dsk[0x31] = 40, 1
dsk[0x34:0x34 + 40] = bytes([19] * 40)
for c in range(40):
    t = bytearray(256)
    t[:12] = b'Track-Info\r\n'
    t[0x10], t[0x14], t[0x15], t[0x16], t[0x17] = c, 2, 9, 0x4E, 0xE5
    for i, r in enumerate(ORDER):
        t[24 + 8 * i:32 + 8 * i] = bytes([c, 0, r, 2, 0, 0, 0, 2])
    dsk += t
    for r in ORDER:
        at = (9 * c + r - 0xC1) * 512
        dsk += image[at:at + 512]
open(out, 'wb').write(dsk)
