#!/usr/bin/env python3
"""Build the Messiah music as a PSID file: the arrangement (tools/arrange.py), the shared player
(../sid-player/player.asm, assembled with ACME) and a PSID v2 header. Song 1 is voiced for the 8580, song 2 is the 6581 fallback.

    python3 tools/build.py [--out build/messiah.sid]      (run in c64/messiah/demo)
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOAD, INIT, PLAY = 0x1000, 0x1000, 0x1003


def field(s):
    b = s.encode('latin-1')[:32]
    return b + bytes(32 - len(b))


def main():
    args = sys.argv[1:]
    out = args[args.index('--out') + 1] if '--out' in args else 'build/messiah.sid'
    os.chdir(HERE)
    os.makedirs('build', exist_ok=True)
    subprocess.run([sys.executable, 'tools/arrange.py', 'src-nsceaux', 'build/music.asm',
                    '--json', 'build/arrangement.json'], check=True)
    # the shared player (../sid-player/player.asm) and this piece's music data; ACME resolves paths from here
    open('build/main.asm', 'w').write('!source "../sid-player/player.asm"\n!source "build/music.asm"\n')
    subprocess.run(['acme', '-f', 'plain', '-o', 'build/player.bin', '-r', 'build/player.lst', 'build/main.asm'], check=True)
    body = open('build/player.bin', 'rb').read()
    h = bytearray(0x7c)
    h[0:4] = b'PSID'
    h[4:6] = (2).to_bytes(2, 'big')
    h[6:8] = (0x7c).to_bytes(2, 'big')
    h[8:10] = (0).to_bytes(2, 'big')                 # the load address is the data's first two bytes
    h[0x0a:0x0c] = INIT.to_bytes(2, 'big')
    h[0x0c:0x0e] = PLAY.to_bytes(2, 'big')
    h[0x0e:0x10] = (2).to_bytes(2, 'big')            # songs: 1 = 8580 voicing, 2 = 6581 fallback
    h[0x10:0x12] = (1).to_bytes(2, 'big')
    h[0x12:0x16] = (3).to_bytes(4, 'big')            # both songs on the CIA timer (100 Hz)
    h[0x16:0x36] = field('For unto us a child is born')
    h[0x36:0x56] = field('G. F. Handel, arr. calcsim')
    h[0x56:0x76] = field('2026 calcsim, CC BY-SA 4.0')
    h[0x76:0x78] = ((1 << 2) | (3 << 4)).to_bytes(2, 'big')  # PAL; 6581 and 8580
    open(out, 'wb').write(bytes(h) + LOAD.to_bytes(2, 'little') + body)
    print(f'{out}: {len(body)} bytes at ${LOAD:04x}-${LOAD + len(body) - 1:04x}')


if __name__ == '__main__':
    main()
