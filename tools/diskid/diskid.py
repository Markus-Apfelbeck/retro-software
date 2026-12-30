#!/usr/bin/env python3
"""diskid: every released disk has a name and an ID of its own.

Commodore's DOS tells one disk from another by the two-byte ID alone: after a change to a disk with the same ID the
drive can go on with the old disk's block map. The name is what a person reads in the directory. Both stand in track 18
sector 0 of a 1541 image, the name at $90 (16 bytes, filled with $A0), the ID at $A2; they are read from the finished
image here, not from the build's arguments.

usage: diskid.py list IMAGE|DIR...
       diskid.py check NEW.d64... -- RELEASED.d64|DIR...
check refuses a new disk whose name or ID a released disk has, or another new one of the same call; exit status 1."""
import os
import sys

HEAD = 357 * 256                                   # track 18 sector 0: 17 tracks of 21 sectors before it
SIZES = (174848, 175531)                           # 35 tracks, without and with the error bytes


def images(paths):
    for p in paths:
        if os.path.isdir(p):
            yield from (os.path.join(p, f) for f in sorted(os.listdir(p)) if f.lower().endswith('.d64'))
        else:
            yield p


def text(raw):
    """PETSCII to ASCII; the shifted letters $C1-$DA count as the plain ones."""
    return ''.join(chr(b - 128 if 0xc1 <= b <= 0xda else b) if 32 <= b < 127 or 0xc1 <= b <= 0xda else f'<{b:02x}>' for b in raw)


def read(path):
    with open(path, 'rb') as f:
        d = f.read()
    if len(d) not in SIZES or d[HEAD:HEAD + 3] != bytes([18, 1, 0x41]):
        sys.exit(f'{path}: not a 1541 image')
    return text(d[HEAD + 0x90:HEAD + 0xa0].rstrip(b'\xa0')), text(d[HEAD + 0xa2:HEAD + 0xa4])


def main():
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == 'list':
        for p in images(a[1:]):
            print('{1}  {0:16}  {2}'.format(*read(p), p))
        return
    if len(a) < 4 or a[0] != 'check' or '--' not in a:
        sys.exit(__doc__)
    cut = a.index('--')
    new, known = list(images(a[1:cut])), [(p, *read(p)) for p in images(a[cut + 1:])]
    if not new or not known:
        sys.exit('diskid: no new disk or no released disk to compare')
    bad = 0
    for p in new:
        name, did = read(p)
        hits = [f'{what} of {q}' for q, n, i in known for what, same in (('ID', i == did), ('name', n == name)) if same]
        print(f'{p}: "{name}" {did}: ' + ('REFUSED, the ' + ', the '.join(hits) if hits else f'its own among {len(known)} disks'))
        bad += bool(hits)
        known.append((p, name, did))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
