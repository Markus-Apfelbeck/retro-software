#!/usr/bin/env python3
"""scale-net.py NET OUT FACTOR: a network of nettrain-small.c with its output times FACTOR, rounded once.

A trained network often says larger or smaller centipawns than the evaluation that the search's margins were tuned for; FACTOR brings it to that size.
The weights stay as they are, so every sum keeps to its byte. Only the tables of products change, and they are made anew from the unrounded outputs in
NET.out, which the trainer writes beside NET. Multiplying the rounded tables instead would round twice. Measured on twelve trial networks of LEO with 12 to
32 sums, which are not published: rounding twice put the value 2.2 to 3.3 centipawns (root mean square) from the exact one, rounding once 1.8 to 3.0. That
is a closer value; no match was played for it.

Refused: a network without its NET.out, a network that does not belong to it (one already scaled, for instance), and a product outside its byte.
OUT gets no OUT.out, so that a scaled network cannot be scaled again: always start from the trained one.
SPDX-License-Identifier: MIT"""
import math
import struct
import sys


def nearest(x):
    """Halves away from zero, as C's roundf()."""
    return int(math.copysign(math.floor(abs(x) + .5), x))


def single(x):
    return struct.unpack("<f", struct.pack("<f", x))[0]


def scaled(data, outputs, factor):
    """The bytes of the scaled network. outputs: centipawns of each full sum, then the constant."""
    views, sums = struct.unpack_from("<ii", data)
    tables = 8 + 770 * sums
    end = tables + 33 * views * sums
    if len(data) < end + 2 or len(outputs) != views * sums + 1:
        raise ValueError("the network and its .out file do not have the same shape")
    new = bytearray(data)
    for h, top in enumerate(outputs[:-1]):
        at = tables + 33 * h
        trained = [max(-127, min(127, nearest(single(single(top * x) / 64)))) for x in range(33)]
        if trained != list(struct.unpack_from("33b", data, at)):
            raise ValueError(f"table {h} is not the one of the .out file: already scaled?")
        table = [nearest(top * factor * x / 64) for x in range(33)]
        if max(map(abs, table)) > 127:
            raise ValueError(f"table {h}: a product does not fit its byte")
        struct.pack_into("33b", new, at, *table)
    struct.pack_into("<h", new, end, nearest(outputs[-1] * factor / 2))
    return bytes(new)


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    net, out, factor = sys.argv[1], sys.argv[2], float(sys.argv[3])
    try:
        with open(net, "rb") as f, open(net + ".out") as g:
            data = scaled(f.read(), [float(x) for x in g.read().split()], factor)
    except (OSError, ValueError) as e:
        sys.exit(f"scale-net.py: {e}")
    with open(out, "wb") as f:
        f.write(data)


if __name__ == "__main__":
    main()
