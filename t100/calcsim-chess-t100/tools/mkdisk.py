#!/usr/bin/env python3
"""mkdisk.py: the program's disk as images: a raw 2D image, D88 (the emulator's form) and ImageDisk (for writing a real
disk). The layouts are those of the T100 Tour's src/fdc/disk.ts in this repository (MIT): 40 x 2 tracks of 4,096 bytes in
the raw file, 35 formatted cylinders, 16 records of 256 bytes MFM a track, cylinder 0 side 0 16 x 128 bytes FM.
    mkdisk.py BUILDDIR LANGDIR VERSION OUTSTEM DAY     (DAY, YYYY-MM-DD: the ImageDisk file's date)
"""
import os
import struct
import sys

TRACK, CYL = 4096, 35
T_STAGE, T_ENGINE, T_PROG, T_LANG, T_SLOTS, NSLOTS = 1, 2, 6, 10, 13, 8       # src/fdc.inc


def raw_image(boot, stage, engine, program, langs, label):
    img = bytearray(b'\xe5' * (CYL * 2 * TRACK)) + bytes((40 - CYL) * 2 * TRACK)
    img[2048:TRACK] = bytes(2048)

    def put(t, data, size):
        assert len(data) <= size, (t, len(data))
        at = (2 + t) * TRACK
        img[at:at + size] = data + bytes(size - len(data))

    assert len(boot) == 256 and boot[0] == 0xF3         # the IPL enters nothing else
    put(0, boot + label.ljust(15 * 256).encode('ascii'), TRACK)
    put(T_STAGE, stage, TRACK)
    put(T_ENGINE, engine, 4 * TRACK)
    put(T_PROG, program, 4 * TRACK)
    for i, l in enumerate(langs):
        put(T_LANG + i, l, TRACK)
    for i in range(NSLOTS):
        put(T_SLOTS + i, b'', TRACK)
    return bytes(img)


def tracks(raw):
    for c in range(CYL):
        for h in range(2):
            size = 128 if c == h == 0 else 256
            base = (c * 2 + h) * TRACK
            yield c, h, size, [raw[base + r * size:base + (r + 1) * size] for r in range(16)]


def d88(raw, name):
    head = bytearray(0x2B0)
    head[:len(name)] = name.encode('ascii')
    out = bytearray()
    for c, h, size, secs in tracks(raw):
        struct.pack_into('<I', head, 0x20 + 4 * (c * 2 + h), len(head) + len(out))
        for r, s in enumerate(secs):
            out += struct.pack('<BBBBHBBB5xH', c, h, r + 1, size >> 8, 16, 0x40 if size == 128 else 0, 0, 0, size) + s
    struct.pack_into('<I', head, 0x1C, len(head) + len(out))
    return bytes(head + out)


def imd(raw, comment, day):
    out = bytearray(f'IMD 1.18: {day[8:]}/{day[5:7]}/{day[:4]} 00:00:00\r\n{comment}\r\n'.encode('ascii') + b'\x1a')
    for c, h, size, secs in tracks(raw):
        out += bytes([2 if size == 128 else 5, c, h, 16, size >> 8]) + bytes(range(1, 17))
        for s in secs:
            out += bytes([2, s[0]]) if s == s[:1] * size else b'\x01' + s
    return bytes(out)


if __name__ == '__main__':
    build, lang, version, stem, day = sys.argv[1:]
    rd = lambda *p: open(os.path.join(*p), 'rb').read()
    engine = bytes(0x100) + rd(build, 'engine.bin')
    assert len(engine) <= 4 * TRACK
    label = (f'CalcSim Chess T100 {version} for the Toshiba T100 and the Toshiba Pasopia PA7010. '
             'Copyright 2026 Markus Apfelbeck. MIT License. Derived from MicroChess, copyright 1976 Peter Jennings. '
             'Games are stored on cylinders 7 to 11.')
    raw = raw_image(rd(build, 'boot.bin'), rd(build, 'stage.bin'), engine, rd(build, 'program.bin'),
                    [rd(lang, f'lang-{l}.bin') for l in ('en', 'de', 'ja')], label)
    for ext, data in (('raw', raw), ('d88.bin', d88(raw, 'CALCSIM CHESS')),
                      ('imd', imd(raw, f'CalcSim Chess T100 {version}, Toshiba T100 and Pasopia PA7010', day))):
        with open(f'{stem}.{ext}', 'wb') as f:
            f.write(data)
    print(f'{stem}: raw, d88.bin, imd')
