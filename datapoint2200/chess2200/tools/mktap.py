#!/usr/bin/env python3
"""mktap.py: the self-booting cassette image of a Datapoint 2200 program (see src/boot.inc).

Record 1: the boot record (image page 0: the loader and the start of io.inc), which RESTART loads at 0 and starts.
Records 2..n: one per page from page 1 to the page of LOADEND-1: [page][256 bytes][check], the
check making the sum of the 258 bytes 0 (mod 256). Last record: [0FFH][START low][START high].
Container: .tap, each record as u32le length, the bytes, u32le length (the bitsavers dumps' format).
usage: mktap.py IMAGE.bin SYMBOLS.sym OUT.tap
"""
import struct, sys

def main():
    img = open(sys.argv[1], 'rb').read()
    sym = {}
    for l in open(sys.argv[2]):
        k, v = l.split()
        sym[k] = int(v, 16)
    recs = [img[:256]]                  # page 0 whole: io.inc's first routines follow the loader (BOOTEND)
    for page in range(1, (sym['LOADEND'] - 1) // 256 + 1):
        body = bytes([page]) + img[page * 256:(page + 1) * 256]
        recs.append(body + bytes([(-sum(body)) & 0xff]))
    recs.append(bytes([0xff, sym['START'] & 0xff, sym['START'] >> 8]))
    out = b''.join(struct.pack('<I', len(r)) + r + struct.pack('<I', len(r)) for r in recs)
    open(sys.argv[3], 'wb').write(out)
    print(f'{sys.argv[3]}: {len(recs)} records, {len(out)} bytes')

if __name__ == '__main__':
    main()
