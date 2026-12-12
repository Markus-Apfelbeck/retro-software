#!/usr/bin/env python3
"""mkdsk: the 720 KB play disk of CalcSim Chess MSX (FAT12, the MSX-DOS 1 layout).

The boot sector's program only returns (RET at 1Eh), so the disk ROM starts Disk BASIC, which runs AUTOEXEC.BAS:
  10 BLOAD"CHESSMSX.BIN",R
No MSX-DOS system files are needed (or allowed: they are not the project's to ship). The files follow each other
contiguously in the order given. Spreading each file's 4 KB blocks apart, so that the head would meet the next block
after the program has copied the last one, was measured on 11 Dec 2026 and moved the load times by -17 to +28
frames, inconsistently: within the noise of where the sectors fall, so the disk stays contiguous.

SOURCE_DATE_EPOCH (reproducible-builds.org) fixes the directory's file times, so a release image is byte-reproducible;
build.sh sets it to the release date.

Source: ASCII Corporation, MSX2 Technical Handbook (Tokyo: ASCII, 1987), ch. 3: the boot sector's parameters, the
FAT, the directory entry.
usage: mkdsk.py OUT.dsk FILE...   (AUTOEXEC.BAS is added first)"""
import sys, os, time

SEC, TOTAL, SPC, FATS, FATSEC, ROOTN = 512, 1440, 2, 2, 3, 112   # 2DD, 9 sectors a track, 2 sectors a cluster
ROOTSEC = 1 + FATS * FATSEC                 # 7
DATASEC = ROOTSEC + ROOTN * 32 // SEC       # 14

def build(out, files):
    img = bytearray(SEC * TOTAL)
    img[0:3] = b'\xeb\xfe\x90'
    img[3:11] = b'CHESSMSX'
    def le16(at, v):
        img[at:at + 2] = v.to_bytes(2, 'little')
    le16(11, SEC); img[13] = SPC; le16(14, 1); img[16] = FATS; le16(17, ROOTN); le16(19, TOTAL)
    img[21] = 0xF9; le16(22, FATSEC); le16(24, 9); le16(26, 2)
    img[0x1E] = 0xC9                        # the boot program: RET (Disk BASIC starts)
    fat = [0xF9, 0xFFF] + [0] * (TOTAL // SPC)
    cluster = 2
    t = time.gmtime(int(os.environ['SOURCE_DATE_EPOCH'])) if os.environ.get('SOURCE_DATE_EPOCH') else time.gmtime()
    dtime = (t.tm_hour << 11) | (t.tm_min << 5) | (t.tm_sec // 2)
    ddate = ((t.tm_year - 1980) << 9) | (t.tm_mon << 5) | t.tm_mday
    for n, (name, data) in enumerate(files):
        base, ext = (name.upper().split('.') + [''])[:2]
        ent = (base.ljust(8)[:8] + ext.ljust(3)[:3]).encode('ascii')
        o = ROOTSEC * SEC + 32 * n
        img[o:o + 11] = ent
        img[o + 11] = 0x20
        le16(o + 22, dtime); le16(o + 24, ddate)
        first = cluster if data else 0
        le16(o + 26, first)
        img[o + 28:o + 32] = len(data).to_bytes(4, 'little')
        nclu = (len(data) + SPC * SEC - 1) // (SPC * SEC)
        chain = list(range(cluster, cluster + nclu))
        cluster += nclu
        for k, c in enumerate(chain):
            fat[c] = chain[k + 1] if k < nclu - 1 else 0xFFF
            s = DATASEC + (c - 2) * SPC
            chunk = data[k * SPC * SEC:(k + 1) * SPC * SEC]
            img[s * SEC:s * SEC + len(chunk)] = chunk
    fb = bytearray(FATSEC * SEC)            # FAT12: two entries in three bytes
    for i in range(0, len(fat) - 1, 2):
        a, b = fat[i], fat[i + 1]
        j = i * 3 // 2
        if j + 2 < len(fb):
            fb[j] = a & 0xFF
            fb[j + 1] = (a >> 8) | ((b & 0x0F) << 4)
            fb[j + 2] = b >> 4
    for f in range(FATS):
        s = (1 + f * FATSEC) * SEC
        img[s:s + len(fb)] = fb
    open(out, 'wb').write(img)

if __name__ == '__main__':
    out = sys.argv[1]
    files = [('AUTOEXEC.BAS', b'10 BLOAD"CHESSMSX.BIN",R\r\n\x1a')]
    for p in sys.argv[2:]:
        files.append((os.path.basename(p), open(p, 'rb').read()))
    build(out, files)
