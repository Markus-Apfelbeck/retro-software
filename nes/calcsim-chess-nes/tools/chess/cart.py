#!/usr/bin/env python3
"""cart.py: the two steps of the chess cartridge's build that are not assembly.

    tools/chess/cart.py zob OUT                     write ZOB, the engine's Zobrist keys, 4,096 bytes
    tools/chess/cart.py ines ENGINE ZOB IMAGE OUT   check the assembled 64 KB PRG-ROM image and write the cartridge

ZOB. On the C64 the engine fills its key table at start-up (ZINIT in leo/engine/zinit.a): sixteen pages from a fixed
seed by Marsaglia's xorshift on four 8-bit words, each output w + y. The NES cartridge keeps the table in its fixed
ROM bank at $E000 instead, where the engine's RAM map has no room for it, so the build computes the same sixteen
pages here. The generator below is ZRND step for step. The cartridge's engine still runs ZINIT at each new game:
its writes to the sixteen pages land in ROM and change nothing, and the 256 bytes of ZCE that follow come from the
generator state those 4,096 calls leave behind, as on the C64.

ines. The image is assembled flat (src/nes/game.a: the real address is the offset in PRG-ROM). Before the header is
put in front of it, the image must start with the engine's bytes as ACME assembled them on their own
(src/nes/core-engine.a, a CBM file whose first two bytes are the load address $8000), and $E000-$EFFF must be ZOB.
The header is NES 2.0: mapper 5 (MMC5), 4 x 16 KB of PRG-ROM, no CHR-ROM, 64 KB of PRG-RAM without a battery, 8 KB
of CHR-RAM, NTSC and PAL in one image (the program measures the frame rate it runs at).
"""
import sys

ZOB_PAGES = 16
ZOB_AT = 0xE000
IMAGE_SIZE = 0x10000
HEADER = bytes([
    0x4E, 0x45, 0x53, 0x1A,  # "NES" EOF
    0x04,                    # PRG-ROM: 4 x 16 KB
    0x00,                    # CHR-ROM: none
    0x50,                    # mapper 5 (low nibble), horizontal arrangement, no battery, no trainer
    0x08,                    # NES 2.0
    0x00,                    # mapper bits 8-11, submapper 0
    0x00,                    # PRG-ROM and CHR-ROM size MSBs
    0x0A,                    # PRG-RAM 64 << 10 = 64 KB, no battery-backed PRG-RAM
    0x07,                    # CHR-RAM 64 << 7 = 8 KB, no battery-backed CHR-RAM
    0x02,                    # timing: multiple regions
    0x00, 0x00,              # no Vs. System or extended console type
    0x01,                    # default expansion device: the standard controllers
])


def zob():
    """The first 16 pages of ZRND's output from ZINIT's seed (leo/engine/zinit.a)."""
    x, y, z, w = 0x5A, 0xC3, 0x1D, 0xE7
    out = bytearray()
    for _ in range(ZOB_PAGES * 256):
        t = ((x << 3) & 0xFF) ^ x
        t ^= t >> 2
        x, y, z = y, z, w
        w = w ^ (w >> 5) ^ t
        out.append((w + y) & 0xFF)
    return bytes(out)


def ines(engine_path, zob_path, image_path, out_path):
    engine = open(engine_path, 'rb').read()
    keys = open(zob_path, 'rb').read()
    image = open(image_path, 'rb').read()
    if engine[:2] != b'\x00\x80':
        sys.exit(f'cart.py: {engine_path} does not load at $8000')
    engine = engine[2:]
    if len(image) != IMAGE_SIZE:
        sys.exit(f'cart.py: {image_path} is {len(image)} bytes, not 64 KB')
    if image[:len(engine)] != engine:
        sys.exit(f"cart.py: the image's engine differs from {engine_path}")
    if image[ZOB_AT:ZOB_AT + len(keys)] != keys:
        sys.exit(f"cart.py: the image's $E000 differs from {zob_path}")
    open(out_path, 'wb').write(HEADER + image)


def main(argv):
    if len(argv) == 2 and argv[0] == 'zob':
        open(argv[1], 'wb').write(zob())
    elif len(argv) == 5 and argv[0] == 'ines':
        ines(*argv[1:])
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
