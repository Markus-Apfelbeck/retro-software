#!/usr/bin/env python3
"""netbanks.py NET.zn OUT [--engine ENGINE.bin]: a network as the RAM banks of the ZX Spectrum 128K's engine (src/xnetzx.asm).

NET.zn: sums a side (16 or 32), the tables' shift, two bytes of bias (0: the odd form), the sums of the empty board, 768 rows (man, square;
P N B R Q K, White's first), and for every sum a table of 256 values. OUT holds one bank of 16,384 bytes for 16 sums (RAM bank 1), two for 32
(banks 1 and 3). Sum k of a bank: its table at C000h + 100h k, its rows in pages D0h + k (White N B R K), E0h + k (Black N B R K) and F0h + k
(White Q, Black Q, White P, Black P), L = 40h x place + 8 x rank + file, and its value on the empty board at F084h + 100h k, where a pawn on the
first rank would be. FE80h-FE82h, FEFEh and FEFFh, pawns on the first and last rank too, are left to the program's interrupt (zeros here).

With --cache, the code of the value cache (build/NAME.b7, src/ncache.asm) stands at C500h of a bank 7 that is zero elsewhere.
With --engine, OUT is what the test harness loads: the engine, then number and bytes of each bank, their count and the mark NETBv1.
"""
import argparse

BANKS = (1, 3)
PLACE = {1: (1, 0), 2: (1, 1), 3: (1, 2), 5: (1, 3), 7: (2, 0), 8: (2, 1), 9: (2, 2), 11: (2, 3), 4: (3, 0), 10: (3, 1), 0: (3, 2), 6: (3, 3)}
PROGRAM = (0x3E80, 0x3E81, 0x3E82, 0x3EFE, 0x3EFF)


def banks(net):
    sums = net[0]
    if sums not in (16, 32) or len(net) != 4 + sums + 768 * sums + 512 * sums or net[2:4] != b"\0\0":
        raise SystemExit("netbanks.py: not a network of 16 or 32 sums in the odd form")
    rows, tables = 4 + sums, 4 + 769 * sums
    out = []
    for first in range(0, sums, 16):
        bank = bytearray(0x4000)
        for k in range(16):
            sum_ = first + k
            bank[k << 8:(k + 1) << 8] = net[tables + 256 * sum_:tables + 256 * (sum_ + 1)]
            for man, (group, place) in PLACE.items():
                at = (group << 12) + (k << 8) + 64 * place
                for square in range(64):
                    if man % 6 == 0 and square // 8 in (0, 7):
                        continue  # no pawn stands there
                    bank[at + square] = net[rows + sums * (64 * man + square) + sum_]
            bank[0x3084 + (k << 8)] = net[4 + sum_]
        assert not any(bank[a] for a in PROGRAM)
        out.append(bytes(bank))
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("net"), p.add_argument("out"), p.add_argument("--engine"), p.add_argument("--cache")
    a = p.parse_args()
    with open(a.net, "rb") as f:
        made = list(zip(BANKS, banks(f.read())))
    if a.cache:
        with open(a.cache, "rb") as f:
            code = f.read()
        made.append((7, bytes(0x500) + code + bytes(0x4000 - 0x500 - len(code))))
    if a.engine:
        with open(a.engine, "rb") as f:
            data = f.read() + b"".join(bytes([n]) + b for n, b in made) + bytes([len(made)]) + b"NETBv1\0"
    else:
        data = b"".join(b for _, b in made)
    with open(a.out, "wb") as f:
        f.write(data)


if __name__ == "__main__":
    main()
