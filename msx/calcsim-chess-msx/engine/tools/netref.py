#!/usr/bin/env python3
"""netref.py NETQ.json FENFILE: the network's integer value n (white's view) per FEN, as net.asm computes it.

The reference for the Z80 gate (harness "netchk"): int16 accumulators with wrap-around, the clamp to 0 .. 255, the
folded 8-bit output tables. One integer per line."""
import json
import sys

CODE = {"P": 1, "N": 2, "K": 3, "B": 5, "R": 6, "Q": 7}


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def net(q, fen):
    acc = list(q["b1"])
    r, f = 7, 0
    for ch in fen.split()[0]:
        if ch == "/":
            r, f = r - 1, 0
        elif ch.isdigit():
            f += int(ch)
        else:
            code = CODE[ch.upper()] | (0 if ch.isupper() else 8)
            row = q["W1"][(code & 7) * 128 + ((r * 16 + f) | (code & 8))]
            acc = [s16(a + w) for a, w in zip(acc, row)]
            f += 1
    n = q["b2"] - 8 * 128
    for i, a in enumerate(acc):
        n = s16(n + q["U"][i][min(max(a, 0), 255)])
    return n


def main():
    q = json.load(open(sys.argv[1]))
    for line in open(sys.argv[2]):
        if line.strip():
            print(net(q, line.split("|")[0].strip()))


if __name__ == "__main__":
    main()
