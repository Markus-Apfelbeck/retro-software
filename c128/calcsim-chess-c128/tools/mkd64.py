#!/usr/bin/env python3
"""mkd64: a 1541-format disk image (D64, 35 tracks, 683 sectors) with a C128 boot sector and PRG files.

The 1571 reads this format in its 1541 mode; the C128's KERNAL boots from track 1 sector 0 (BOOT_CALL reads it
wherever the BAM says it is free or not; the image marks it used so no file is written over it).
Layout as Commodore's DOS writes it: the BAM in track 18 sector 0 (the disk name and id at $90), the directory from
18/1; files from track 1 upwards (18 skipped), sectors chained (next track, next sector; a last sector holds the
index of its last byte), interleave 10 within a track as the DOS uses.
usage: mkd64.py OUT.d64 "DISK NAME" ID BOOTSECTOR.bin|- NAME=FILE.prg ..."""
import sys

SPT = [0] + [21] * 17 + [19] * 7 + [18] * 6 + [17] * 5          # sectors per track, tracks 1..35
OFF = [0] * 36
for t in range(2, 36):
    OFF[t] = OFF[t - 1] + SPT[t - 1]


def petscii(s, n):
    b = s.upper().encode('ascii')
    assert len(b) <= n, s
    return b + b'\xa0' * (n - len(b))


def main():
    out, dname, did, boot, files = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5:]
    img = bytearray(683 * 256)
    used = {t: set() for t in range(1, 36)}

    def sec(t, s):
        return (OFF[t] + s) * 256

    if boot != '-':
        b = open(boot, 'rb').read()
        assert len(b) == 256, f"{boot}: {len(b)} bytes, want 256"
        img[sec(1, 0):sec(1, 0) + 256] = b
        used[1].add(0)
    used[18] |= {0, 1}
    dirents = []
    nxt = [1, 0]                                  # the allocation cursor: track, sector

    def alloc():
        t, s = nxt
        while True:
            if t == 18:
                t, s = 19, 0
            for k in range(SPT[t]):
                c = (s + 10 * k) % SPT[t]
                if c not in used[t]:
                    used[t].add(c)
                    nxt[0], nxt[1] = t, (c + 10) % SPT[t]
                    return t, c
            t, s = t + 1, 0
            assert t <= 35, "disk full"

    for spec in files:
        name, path = spec.split('=', 1)
        data = open(path, 'rb').read()
        chunks = [data[i:i + 254] for i in range(0, len(data), 254)] or [b'']
        secs = [alloc() for _ in chunks]
        for i, (c, (t, s)) in enumerate(zip(chunks, secs)):
            o = sec(t, s)
            if i + 1 < len(secs):
                img[o], img[o + 1] = secs[i + 1]
            else:
                img[o], img[o + 1] = 0, len(c) + 1
            img[o + 2:o + 2 + len(c)] = c
        dirents.append((name, secs[0], len(secs)))
    assert len(dirents) <= 8, "one directory sector only"
    d = sec(18, 1)
    img[d], img[d + 1] = 0, 0xff
    for i, (name, (t, s), n) in enumerate(dirents):
        e = d + 32 * i
        img[e + 2] = 0x82                         # PRG, closed
        img[e + 3], img[e + 4] = t, s
        img[e + 5:e + 21] = petscii(name, 16)
        img[e + 30], img[e + 31] = n & 0xff, n >> 8
    bam = sec(18, 0)
    img[bam:bam + 4] = bytes([18, 1, 0x41, 0])
    for t in range(1, 36):
        free = [s for s in range(SPT[t]) if s not in used[t]]
        bits = sum(1 << s for s in free)
        img[bam + 4 * t:bam + 4 * t + 4] = bytes([len(free), bits & 0xff, (bits >> 8) & 0xff, bits >> 16])
    img[bam + 0x90:bam + 0xa0] = petscii(dname, 16)
    img[bam + 0xa0:bam + 0xa2] = b'\xa0\xa0'
    img[bam + 0xa2:bam + 0xa4] = did.upper().encode('ascii')[:2].ljust(2, b' ')
    img[bam + 0xa4] = 0xa0
    img[bam + 0xa5:bam + 0xa7] = b'2A'
    img[bam + 0xa7:bam + 0xab] = b'\xa0' * 4
    open(out, 'wb').write(img)
    for name, (t, s), n in dirents:
        print(f"{name}: {n} blocks from {t}/{s}")


main()
