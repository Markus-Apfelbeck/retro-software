#!/usr/bin/env python3
"""mkdisk.py BUILD OUT.dsk: the disk of CalcSim Chess CoCo, 35 tracks for Disk Extended Color BASIC. RUN "CHESS" starts it.

The disk's structure is Tandy's ("Color Computer Disk System", pp. 58-59). The manuals do not give the bytes inside a file of SAVEM or of
SAVE ,A; they were measured on Disk Extended Color BASIC 1.1's output (README.md, "The disk")."""
import os
import sys

TRACK, SECTOR = 18, 256
BASIC = ['10 CLS:PRINT"CALCSIM CHESS COCO 2026.2":PRINT"LOADING FRANZ, 15 SECONDS"', '20 CLEAR 200,&H2FFF', '30 LOADM"FRANZ":EXEC', '40 PRINT"THE DISK CANNOT BE READ"']


def load(name):
    with open(name + '.bin', 'rb') as f:
        image = f.read()
    with open(name + '.sym', encoding='utf-8') as f:
        return image, {w[1]: int(w[0], 16) for w in map(str.split, f)}


def machine_file(segments, entry):
    """What SAVEM writes: 0, length, address and bytes for each segment; $FF, 0, the entry address."""
    out = b''
    for at, data in segments:
        out += b'\0' + len(data).to_bytes(2, 'big') + at.to_bytes(2, 'big') + data
    return out + b'\xFF\0\0' + entry.to_bytes(2, 'big')


def program_file(parts):
    """The bytes of `parts` (data, address, first block of its map) behind a table of copies, for loader.asm: into blocks $30 to $33."""
    chunks, at = [], 256
    for data, first, base in parts:
        while data:
            n = min(len(data), 0x2000 - (first & 0x1FFF), 0x2000 - (at & 0x1FFF))
            chunks.append((0x30 + (at >> 13), 0x4000 + (at & 0x1FFF), base + (first >> 13), 0x2000 + (first & 0x1FFF), data[:n]))
            data, first, at = data[n:], first + n, at + n
    table = b''.join(bytes([a]) + b.to_bytes(2, 'big') + bytes([c]) + d.to_bytes(2, 'big') + len(e).to_bytes(2, 'big') for a, b, c, d, e in chunks) + b'\xFF'
    assert len(table) <= 256 and at <= 0x8000
    return table.ljust(256, b'\0') + b''.join(c[4] for c in chunks)


class Disk:
    def __init__(self):
        self.image = bytearray(b'\xFF' * 35 * TRACK * SECTOR)
        self.fat, self.entries = bytearray(b'\xFF' * 68), []

    def add(self, name, ending, kind, ascii_flag, data):
        sectors = -(-len(data) // SECTOR)
        # from the directory outwards, as short a way for the head as possible
        order = sorted((g for g in range(68) if self.fat[g] == 0xFF), key=lambda g: (abs((g >> 1) + (g >= 34) - 17), g))
        chain = order[:-(-sectors // 9)]
        for i, g in enumerate(chain):
            piece = data[i * 9 * SECTOR:(i + 1) * 9 * SECTOR]
            at = (((g >> 1) + (g >= 34)) * TRACK + 9 * (g & 1)) * SECTOR
            self.image[at:at + len(piece)] = piece
            self.fat[g] = chain[i + 1] if i + 1 < len(chain) else 0xC0 + -(-len(piece) // SECTOR)
        last = (len(data) - 1) % SECTOR + 1
        self.entries.append(name.ljust(8).encode() + ending.ljust(3).encode() + bytes([kind, ascii_flag, chain[0]]) + last.to_bytes(2, 'big') + bytes(16))

    def write(self, path):
        base = 17 * TRACK * SECTOR
        self.image[base + SECTOR:base + 2 * SECTOR] = bytes(self.fat) + bytes(SECTOR - 68)
        entries = b''.join(self.entries)
        self.image[base + 2 * SECTOR:base + 2 * SECTOR + len(entries)] = entries
        with open(path, 'wb') as f:
            f.write(self.image)


def main():
    build, out = sys.argv[1:]
    disk = Disk()
    loader, at = load(os.path.join(build, 'loader'))
    disk.add('CHESS', 'BAS', 0, 0xFF, ('\r' + ''.join(line + '\r' for line in BASIC)).encode())
    disk.add('FRANZ', 'BIN', 2, 0, machine_file([(at['LOADER'], loader[:at['LOADEND'] - at['LOADER']])], at['LOADER']))
    pictures, _ = load(os.path.join(build, 'pictures'))
    module, d = load(os.path.join(build, 'disk'))
    for form, name in ((0, 'FRANZ09'), (1, 'FRANZ63')):
        image, s = load(os.path.join(build, f'coco{form}'))
        start = s['CODE']
        disk.add(name, 'DAT', 1, 0, program_file([(image[:s['CODEEND'] - start], start, 0x38), (image[s['PROG'] - start:s['PROGEND'] - start], s['PROG'], 0x38),
                                                  (pictures, 0xA000, 0x34 - 5), (module[:d['DISKEND'] - 0x2000], 0x2000, 0x36 - 1)]))
    disk.write(out)
    print(f'{out}: {disk.fat.count(0xFF)} of 68 granules free')


if __name__ == '__main__':
    main()
