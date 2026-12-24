#!/usr/bin/env python3
"""packhunk: a hunk file made smaller for the intro's loader (amiga/intro.c): python3 tools/packhunk.py PROGRAM OUT

  long     "WPK1"
  long     the number of hunks, then a long for each as in HUNK_HEADER: its longs, bit 30: chip memory, bit 31: no contents
  then, for each hunk that has contents, a stream of its bytes, and last a stream of the relocations

A stream is a long, the bytes it gives, then items:
  0nnnnnnn                    n + 1 bytes follow as they are
  10nnnnnn oooooooo           n + 2 bytes again, from o + 1 bytes back
  11nnnnnn oooooooo oooooooo  n + 3 bytes again, from o + 1 bytes back
No item needs more than 129 bytes of input, so the loader can unpack what has come while the disk brings more. The items are
the cheapest way through the bytes (a shortest path from the end), over the longest matches near and far.

The relocations: for each hunk with contents and each target hunk a list of the steps from one long to the next, halved: a byte
from 1 to 254, or 255 and a word; 0 ends the list. The word 65535 is a step to no long, on the way to one farther off. The first step is from the hunk's begin, plus 2.

Our own code, MIT licence.
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import elf2hunk  # noqa: E402

NEAR, FAR, CHAIN = 256, 65536, 96


def longest(b, i, at, room):
    k = 0
    while k < room and b[at + k] == b[i + k]:
        k += 1
    return k


def pack(b):
    n, heads, choice = len(b), {}, []
    for i in range(n):                                  # the longest match near and far
        best = [(0, 0), (0, 0)]
        for size in (3, 2):
            chain = heads.setdefault((size, b[i:i + size]), []) if i + size <= n else []
            for at in reversed(chain[-CHAIN:]):
                back = i - at
                if back > FAR:
                    break
                k = longest(b, i, at, min(66, n - i))
                if back <= NEAR and min(k, 65) > best[0][0]:
                    best[0] = (min(k, 65), back)
                if size == 3 and k > best[1][0]:
                    best[1] = (k, back)
            if i + size <= n:
                chain.append(i)
        choice.append(best)
    cost, take = [0] * (n + 1), [None] * n
    for i in range(n - 1, -1, -1):
        c, t = cost[i + 1] + 1.02 + (0.6 if i + 1 < n and take[i + 1] else 0), None
        for (k, back), price, least in ((choice[i][0], 2, 2), (choice[i][1], 3, 3)):
            for m in range(least, k + 1):
                if cost[i + m] + price < c:
                    c, t = cost[i + m] + price, (m, back, price)
        cost[i], take[i] = c, t
    out, i, plain = bytearray(struct.pack(">I", n)), 0, bytearray()

    def flush():
        for j in range(0, len(plain), 128):
            out.append(len(plain[j:j + 128]) - 1)
            out.extend(plain[j:j + 128])
        plain.clear()
    while i < n:
        if not take[i]:
            plain.append(b[i])
            i += 1
            continue
        flush()
        m, back, price = take[i]
        out.extend([128 | m - 2, back - 1] if price == 2 else [192 | m - 3, back - 1 >> 8, back - 1 & 255])
        i += m
    flush()
    return bytes(out)


def unpack(p, at):
    n, = struct.unpack_from(">I", p, at)
    at, out = at + 4, bytearray()
    while len(out) < n:
        c = p[at]
        if c < 128:
            out += p[at + 1:at + c + 2]
            at += c + 2
            continue
        if c < 192:
            k, back, at = (c & 63) + 2, p[at + 1] + 1, at + 2
        else:
            k, back, at = (c & 63) + 3, (p[at + 1] << 8 | p[at + 2]) + 1, at + 3
        for _ in range(k):
            out.append(out[-back])
    return bytes(out), at


def steps(offsets):
    out, last = bytearray(), -2
    for o in sorted(offsets):
        d = (o - last) // 2
        while d >= 65535:
            out += b"\xff\xff\xff"
            d -= 65535
        out += bytes([d]) if d < 255 else b"\xff" + struct.pack(">H", d)
        last = o
    return bytes(out) + b"\0"


def main(argv):
    with open(argv[1], "rb") as f:
        blob = f.read()
    hunks, relocs = elf2hunk.read_hunks(blob)
    out = b"WPK1" + struct.pack(">I", len(hunks)) + b"".join(
        struct.pack(">I", struct.unpack_from(">I", blob, 20 + 4 * i)[0] | (not isinstance(h, bytes)) << 31) for i, h in enumerate(hunks))
    parts = [h for h in hunks if isinstance(h, bytes)]
    parts.append(b"".join(steps(o for (i, o), h in relocs.items() if i == k and h == t)
                          for k, h0 in enumerate(hunks) if isinstance(h0, bytes) for t in range(len(hunks))))
    for p in parts:
        s = pack(p)
        if unpack(s, 0) != (p, len(s)):
            raise SystemExit("packhunk: a stream does not unpack to what it was made of")
        out += s
    with open(argv[2], "wb") as f:
        f.write(out)
    print("packhunk: %s: %d bytes from %d" % (argv[2], len(out), len(blob)))


if __name__ == "__main__":
    main(sys.argv)
