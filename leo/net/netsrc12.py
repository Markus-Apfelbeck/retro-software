#!/usr/bin/env python3
"""netsrc12.py NET OUTDIR: the sources of a network with two views of 12 or 16 sums, turned by their own kings (the C64's,
engine/nnet12.a), from the trainer's file. Every byte is modulo 255.

OUTDIR/nnw12.a   the bias, the first page of every kind's weights by LEO's piece code, the ramp's top
OUTDIR/nnwt12.a  the weights, the squares' rows and the ramp over a whole byte, as macros (engine/nnform.a places them)
"""
import os
import struct
import sys

# The kinds' homes: White's P N B R Q K, then Black's. The two pawns stand one behind the other: White's last rank and Black's
# first are 192 bytes that no pawn needs.
HOMES12 = (0xAC00, 0xB200, 0x8600, 0xA200, 0x8000, 0xB800, 0xAF00, 0xB500, 0x8900, 0xA500, 0x8300, 0xBB00)
# 16 sums: four pages a kind; the knights and rooks take the bitmap's first 4 KB (the board in characters, FCHB)
HOMES16 = (0xAC00, 0xE000, 0x8800, 0xE800, 0x8000, 0xB400, 0xB000, 0xE400, 0xA200, 0xEC00, 0x8400, 0xB800)
KIND = {1: 0, 2: 1, 5: 2, 6: 3, 7: 4, 3: 5}


def lines(b):
    return "".join("\t!byte " + ", ".join(f"${x:02x}" for x in b[i:i + 16]) + "\n" for i in range(0, len(b), 16))


def main(net, out):
    data = open(net, "rb").read()
    views, H = struct.unpack_from("<ii", data)
    HOMES = {12: HOMES12, 16: HOMES16}[H]
    assert views == 2 and len(data) == 8 + 768 * H + 2 * H + 66 * H + 2 + 2 * H
    weights = [struct.unpack_from(f"<{H}b", data, 8 + H * i) for i in range(768)]
    bias = struct.unpack_from(f"<{H}h", data, 8 + 768 * H)
    ramps = [struct.unpack_from("<33b", data, 8 + 770 * H + 33 * k) for k in range(2 * H)]
    middles = set(struct.unpack_from(f"<{H}h", data, len(data) - 2 * H))
    ramp, middle = ramps[0], middles.pop()
    group = min(5 if H == 12 else 6, 255 // max(ramp))  # the engine's NNG: so many ramps are added in one byte
    assert not middles and not any(data[-2 * H - 2:-2 * H]) and min(ramp) == 0 and group >= 5
    for k, r in enumerate(ramps):
        assert r == tuple(x if (k % H + k // H) % 2 == 0 else -x for x in ramp), "the sums do not share one ramp"
    with open(os.path.join(out, "nnw12.a"), "w") as f:
        f.write("; written by leo/net/netsrc12.py\n")
        f.write(f"!ifndef NNG {{ NNG = {group} }}\t; so many ramps in a row pass no 255 (the ramp's top is {max(ramp)})\n")
        f.write("NNBIAS" + lines([b % 255 for b in bias]))
        f.write("NNBH" + lines([0 if (c & 7) not in KIND else HOMES[KIND[c & 7] + 6 * (c >> 3)] >> 8 for c in range(16)]))
    with open(os.path.join(out, "nnwt12.a"), "w") as f:
        f.write("; written by leo/net/netsrc12.py\n")
        for kind, home in enumerate(HOMES):
            block = [w % 255 for square in range(64) for w in weights[64 * kind + square]]
            f.write(f"NNW{kind} = ${home:04x}\n!macro nnw{kind} {{\n")
            if kind in (0, 6):  # the pawns' ranks 2 to 7: what else lies in the block is free
                block = block[8 * H:56 * H]
            f.write(lines(block) + "}\n")
            if kind == 5:       # a view's own king stands on files e to h: by rank, half a rank's bytes
                for r in range(8):
                    f.write(f"!macro nnk{r} {{\n" + lines(block[8 * H * r + 4 * H:8 * H * (r + 1)]) + "}\n")
        # The four kinds at $8000 are stored in two pieces, 10 pages and 2 (engine/nnform12.a)
        far = [w % 255 for kind in ((4, 10, 2, 8) if H == 12 else (4, 10, 2)) for w in (w for square in range(64) for w in weights[64 * kind + square])]
        f.write("!macro nnfar1 {\n" + lines(far[:2560]) + "}\n!macro nnfar2 {\n" + lines(far[2560:]) + "}\n")
        row = [H * ((n >> 4) * 8 + (n & 7)) for n in range(128)]
        f.write("!macro nnrows {\nNNRL" + lines([row[n & 0x77] >> 8 if n & 8 else row[n] & 255 for n in range(128)]) + "}\n")
        values = [ramp[max(0, min(32, middle + (b - middle + 127) % 255 - 127))] for b in range(256)]
        f.write("!macro nnramp {\nNNRAMP" + lines(values) + "}\n")


main(*sys.argv[1:])
