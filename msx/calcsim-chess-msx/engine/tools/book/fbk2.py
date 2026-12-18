#!/usr/bin/env python3
"""fbk2.py - the opening book file of the MSX engine (engine/data/book.bin, BOOK.BIN), read and written.

The format is book.asm's (FBOOK2, inherited from CalcSim Chess C64):

    "FBK2", offset of BOOKW (word, little endian, from the file's start), offset of BOOKB (word);
    BOOKW and BOOKB: lines from the start position, front-coded. Per line a byte k (the plies it shares with the line
    before it), then the line's further moves as (from, to) bytes in 0x88 numbering (rank * 16 + file), then FFh.
    FEh ends a book. A from byte with bit 3 set (08h, never set in a 0x88 square) marks a path-only move: the walker
    matches it against the game but never offers it.

BOOKW is walked when White is to move, BOOKB when Black is. The walker reads at most 40 plies a line and ends a walk
at the segment's end, so the file may hold at most 4,096 bytes (B000h-BFFFh).

Usage:
    fbk2.py dump BOOK.BIN          every line of both books in UCI, path-only moves marked with '*'

As a module: read(bytes) -> {"W": [line, ...], "B": [...]}, a line being a list of (uci, path_only);
write({"W": ..., "B": ...}) -> bytes (the lines sorted, so that front coding shares the longest prefixes).
"""
import sys

MAGIC = b"FBK2"
MAXPLY = 40          # book.asm BKMAXP: plies a line, and the shared-ply count must stay below it
MAXSIZE = 4096       # BKBASE = B000h up to the segment's end at C000h
PATH = 0x08          # the path-only mark in a from byte


def sq_name(s):
    return "abcdefgh"[s & 7] + "12345678"[s >> 4]


def sq_of(n):
    return ((ord(n[1]) - ord("1")) << 4) | (ord(n[0]) - ord("a"))


def _read_book(b, at):
    lines, prev = [], []
    while True:
        k = b[at]
        at += 1
        if k == 0xFE:
            return lines
        if k >= MAXPLY or k > len(prev):
            raise ValueError(f"shared-ply count {k} at {at - 1:#x} (line before: {len(prev)} plies)")
        cur = prev[:k]
        while b[at] != 0xFF:
            f, t = b[at], b[at + 1]
            at += 2
            if (f & 0x77) != (f & ~PATH & 0xFF) or t & 0x88:
                raise ValueError(f"not a 0x88 move {f:02x} {t:02x} at {at - 2:#x}")
            cur.append((sq_name(f & 0x77) + sq_name(t), bool(f & PATH)))
        at += 1
        if len(cur) > MAXPLY:
            raise ValueError(f"a line of {len(cur)} plies")
        lines.append(cur)
        prev = cur


def read(b):
    if b[:4] != MAGIC:
        raise ValueError("no FBK2 header")
    w = int.from_bytes(b[4:6], "little")
    bb = int.from_bytes(b[6:8], "little")
    return {"W": _read_book(b, w), "B": _read_book(b, bb)}


def _key(line):
    return [(u, p) for u, p in line]


def _write_book(lines):
    out = bytearray()
    prev = []
    for line in sorted(lines, key=_key):
        k = 0
        while k < min(len(prev), len(line)) and prev[k] == line[k]:
            k += 1
        if k == len(line):
            raise ValueError(f"a line repeats or is a prefix of the line before: {' '.join(u for u, _ in line)}")
        assert k < MAXPLY and len(line) <= MAXPLY
        out.append(k)
        for u, p in line[k:]:
            out.append(sq_of(u[0:2]) | (PATH if p else 0))
            out.append(sq_of(u[2:4]))
        out.append(0xFF)
        prev = line
    out.append(0xFE)
    return out


def write(books):
    w = _write_book(books["W"])
    b = _write_book(books["B"])
    out = bytearray(MAGIC) + (8).to_bytes(2, "little") + (8 + len(w)).to_bytes(2, "little") + w + b
    if len(out) > MAXSIZE:
        raise ValueError(f"{len(out)} bytes, more than the segment's {MAXSIZE}")
    return bytes(out)


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "dump":
        bk = read(open(sys.argv[2], "rb").read())
        for side in ("W", "B"):
            for line in bk[side]:
                print(side, " ".join(u + ("*" if p else "") for u, p in line))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
