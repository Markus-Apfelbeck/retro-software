#!/usr/bin/env python3
"""overlays.py: cut the exhibit's two disk overlays, CHESS64.STA and CHESS64.SAV, out of a SAVIMG build.

The overlays are code that the exhibit loads from the play disk after a game (the statistics' display, the score
file's disk work). They run at fixed addresses inside RAM that the program also uses for other things, so they are
not part of CHESS64.MAIN's load image. To give them the main program's symbols they are assembled together with it:
the build of the exhibit with SAVIMG = 1 appends them to the very end of the load image, each assembled with
!pseudopc for its run address (src/chess64.a, near its end). Every byte before them must equal the exhibit's own
build; this script checks that, runs the memory-map check on the SAVIMG build, and writes each overlay as a PRG
whose load address is its run address:
    CHESS64.STA  STALD .. STALD + (STAEND - STARUN), loaded to STARUN ($7C00)
    CHESS64.SAV  SAVLD .. SAVLD + (SAVEND - SAVRUN), loaded to SAVRUN ($7900)
The program jumps to STARUN + 2 for the display (STSHOW), which the script also checks.

usage: overlays.py EXHIBIT SAVIMG OUTDIR
  EXHIBIT  the exhibit's build without the extension (EXHIBIT.prg)
  SAVIMG   the SAVIMG build without the extension (SAVIMG.prg, SAVIMG.sym)
  OUTDIR   receives chess64-sta.prg and chess64-sav.prg
Exit status 0 when both were written, 1 on any check that fails."""
import hashlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import memmap                                   # noqa: E402  (the build's memory-map check, tools/memmap.py)


def symbols(path):
    """ACME's symbol list ("NAME = $hex ; comment") as a dict of integers"""
    sym = {}
    for line in open(path):
        words = line.split(';')[0].replace('=', ' ').split()
        if len(words) >= 2 and words[1].startswith('$'):
            sym[words[0]] = int(words[1][1:], 16)
    return sym


def main():
    if len(sys.argv) != 4:
        print(__doc__.split('\n\n')[-1])
        return 2
    exhibit, savimg, outdir = sys.argv[1:]
    sym = symbols(savimg + '.sym')
    img = open(savimg + '.prg', 'rb').read()
    ship = open(exhibit + '.prg', 'rb').read()
    if img[:len(ship)] != ship:
        print('overlays: the SAVIMG build differs from the exhibit before the overlays')
        return 1
    errors, _, _ = memmap.check(savimg, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'memmap.txt'))
    if errors:
        print('\n'.join('memmap (SAVIMG build): ' + e for e in errors))
        return 1
    if sym.get('STSHOW') != sym['STARUN'] + 2:
        print('overlays: STSHOW is not at CHESS64.STA + 2, where the program jumps')
        return 1
    base = img[0] | img[1] << 8                 # the load address of the image; the data start after its 2 bytes
    for name, ld, run, end in (('chess64-sta.prg', 'STALD', 'STARUN', 'STAEND'),
                               ('chess64-sav.prg', 'SAVLD', 'SAVRUN', 'SAVEND')):
        off = sym[ld] - base + 2
        n = sym[end] - sym[run]
        out = bytes([sym[run] & 0xff, sym[run] >> 8]) + img[off:off + n]
        open(os.path.join(outdir, name), 'wb').write(out)
        print(f'{name}  {n} bytes at ${sym[run]:04X}  sha256 {hashlib.sha256(out).hexdigest()}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
