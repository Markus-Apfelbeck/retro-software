#!/usr/bin/env python3
"""mkimage.py: the boot file of CalcSim Chess MZ-2500 and its disk (M-008).

The IPL reads a program into the blocks of its load list, 8 KB each, in list order, from consecutive records
(M-002, M-003). The file is therefore the blocks' contents in that order:

  block  from                         becomes
  0Ch    build/img-0000.bin 0000h     window 0: page 0 + the engine
  0Dh    build/img-0000.bin 2000h     window 1: the engine
  02h    build/img-8000.bin 0000h     window 4: page 2, the program's pair
  03h    build/img-8000.bin 2000h     window 5
  0Eh    build/img-c000.bin           window 6: the program's code
  0Ah    build/img-e000.bin           (copied to 0Fh by BOOT: window 7)
  18h    kpk-a.bin                    the engine's segment 18h (KPK, side to move)
  19h    (rest of kpk-a, zeros)
  1Ah    kpk-d.bin 0000h-1FFFh        the engine's segment 1Ah (KPK, defender)
  1Bh    kpk-d.bin 2000h-2FFFh (the engine's own book stays off: M-011)
  28h..  build/mzbook.bin, the program's book (tools/mzbook.py), in the MZ-2531's extended graphics VRAM:
         as many 8 KB blocks as it needs (at most 8)

Run map (windows 0-6): 0Ch 0Dh 00h 01h 02h 03h 0Eh; execution at 0000h.
Usage: mkimage.py BUILD_DIR DATA_DIR OUT.d88
"""
import os
import subprocess
import sys

B = 0x2000


def main():
    build, data, out = sys.argv[1:4]
    rd = lambda *p: open(os.path.join(*p), "rb").read()
    lo, pg2, c6, e7 = rd(build, "img-0000.bin"), rd(build, "img-8000.bin"), rd(build, "img-c000.bin"), rd(build, "img-e000.bin")
    kpka, kpkd, book = rd(data, "kpk-a.bin"), rd(data, "kpk-d.bin"), rd(build, "mzbook.bin")
    assert len(lo) == 2 * B and len(pg2) == 2 * B and len(c6) == B and len(e7) == B
    assert len(kpka) <= 2 * B and len(kpkd) <= 2 * B and len(book) <= 8 * B
    nbook = -(-len(book) // B)
    image = (lo + pg2 + c6 + e7 + kpka.ljust(2 * B, bytes(1)) + kpkd.ljust(2 * B, bytes(1))
             + book.ljust(nbook * B, bytes(1)))
    path = os.path.join(build, "chess.bin")
    open(path, "wb").write(image)
    here = os.path.dirname(os.path.abspath(__file__))
    subprocess.run([sys.executable, os.path.join(here, "mkd88.py"), out, path, "--name", "CHESS",
                    "--load-blocks", ",".join(["0c", "0d", "02", "03", "0e", "0a", "18", "19", "1a", "1b"]
                                             + [f"{0x28 + i:02x}" for i in range(nbook)]),
                    "--run-map", "0c,0d,00,01,02,03,0e"], check=True)


if __name__ == "__main__":
    main()
