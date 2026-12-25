#!/usr/bin/env python3
"""netsrc.py NET OUTDIR: write a network file as the assembler sources of LEO VIII's match form.

The network has two views of the board, one from each side, with the same weights: H = 8 sums a view, each the total
of one signed byte for every man on the board, by its kind, colour and square. A sum is clipped to 0 .. 32 and passes
one common ramp; the sums' signs in the answer alternate.

NET (little endian): two int32 (views, H); 768 x H int8, the weights by kind (P N B R Q K, then the other side's) x 64
+ square (a1 = 0); H int16, the bias; 2 H x 33 int8, the ramp of every sum over 0 .. 32; int16, the constant (0); H
int16, the middle of every sum's range, from which a byte is read back as a signed number.

OUTDIR/nnw.a   the bias, and the page of every kind's weights by LEO's piece code
OUTDIR/nnw128.a  the same for the Commodore 128, whose weights lie elsewhere (engine/mach/c128.a)
OUTDIR/nnwt.a  the weights, the squares' row addresses and the ramp over a whole byte, as macros (engine/nnform.a
               puts them where the match form has room)
"""
import os
import struct
import sys

KINDS = 12                      # 0-5 White's P N B R Q K, 6-11 Black's
SIZE = 512                      # bytes of one kind's weights: 64 rows of 8
# The page-aligned homes of the twelve kinds. The two colours of a kind lie two pages apart on even pages, so that the
# other side's view of a man is its address with one EOR of the page.
HOMES = (0x8000, 0x8400, 0x8800, 0x9C00, 0xA000, 0xA400, 0x8200, 0x8600, 0x8A00, 0x9E00, 0xA200, 0xA600)
# The same on the Commodore 128: in the RAM behind its I/O block and where the hand-made evaluation had its tables
HOMES128 = (0xD000, 0xD400, 0xDC00, 0xB000, 0xB400, 0xB800, 0xD200, 0xD600, 0xDE00, 0xB200, 0xB600, 0xBA00)
# LEO's piece codes 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q (+ 8 for Black) -> the network's kinds
KIND = {1: 0, 2: 1, 5: 2, 6: 3, 7: 4, 3: 5}


def read(path):
    with open(path, "rb") as f:
        data = f.read()
    views, h = struct.unpack_from("<ii", data)
    if (views, h) != (2, 8):
        raise SystemExit(f"{path}: {views} views of {h} sums, not 2 of 8")
    at = 8
    weights = [struct.unpack_from(f"<{h}b", data, at + h * i) for i in range(64 * KINDS)]
    at += 64 * KINDS * h
    bias = struct.unpack_from(f"<{h}h", data, at)
    at += 2 * h
    ramps = [struct.unpack_from("<33b", data, at + 33 * k) for k in range(2 * h)]
    at += 66 * h
    constant = struct.unpack_from("<h", data, at)[0]
    middles = set(struct.unpack_from(f"<{h}h", data, at + 2))
    ramp = ramps[0]
    for k, r in enumerate(ramps):
        sign = 1 if (k % h + k // h) % 2 == 0 else -1
        if tuple(sign * x for x in ramp) != r:
            raise SystemExit(f"{path}: the sums do not share one ramp with alternating signs")
    if constant or len(middles) != 1:
        raise SystemExit(f"{path}: a constant, or more than one middle")
    return h, weights, bias, ramp, middles.pop()


def row(square):
    """Offset of a square's 8 weights in its kind's 512 bytes: ranks 5-8 on the second page, and ranks r and 9 - r at
    the same low byte, so that both views of a man use one low byte."""
    rank, file = divmod(square, 8)
    return (rank >> 2) * 256 + min(rank, 7 - rank) * 64 + file * 8


def lines(values, per=16):
    return "".join("\t!byte " + ", ".join(f"${v & 255:02x}" for v in values[i:i + per]) + "\n"
                   for i in range(0, len(values), per))


def main(net, out):
    h, weights, bias, ramp, middle = read(net)
    name = os.path.basename(net)

    def page(homes, code):
        kind = KIND.get(code & 7)
        return 0 if kind is None else homes[kind + 6 * (code >> 3 & 1)] >> 8

    for out_name, homes in (("nnw.a", HOMES), ("nnw128.a", HOMES128)):
        flip = homes[0] >> 8 ^ homes[6] >> 8 ^ 1
        with open(os.path.join(out, out_name), "w") as f:
            f.write(f"; written by leo/net/netsrc.py from leo/net/{name}\n")
            f.write("NNBIAS\t" + lines(list(bias) * 2, h).lstrip("\t"))
            f.write("NNBH" + lines([page(homes, c) for c in range(16)]))
            f.write(f"NNVX = {flip}\t\t; a man's page EOR this: the other view's\n")

    def answer(byte):
        s = middle + ((byte - middle + 128) & 255) - 128
        return ramp[max(0, min(32, s))]

    with open(os.path.join(out, "nnwt.a"), "w") as f:
        f.write(f"; written by leo/net/netsrc.py from leo/net/{name}\n")
        for kind, home in enumerate(HOMES):
            block = bytearray(SIZE)
            for square in range(64):
                at = row(square)
                block[at:at + h] = bytes(w & 255 for w in weights[64 * kind + square])
            f.write(f"NNW{kind} = ${home:04x}\n!macro nnw{kind} {{\n{lines(block)}}}\n")
        rows = [0 if n & 8 else row((n >> 4) * 8 + (n & 7)) & 255 for n in range(128)]
        f.write("!macro nnrows {\nNNRL" + lines(rows) + "}\n")
        f.write("!macro nnramp {\nNNRAMP" + lines([answer(b) for b in range(256)]) + "}\n")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(*sys.argv[1:])
