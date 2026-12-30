#!/usr/bin/env python3
"""mkrom.py id OUT ENGINE NET1 NET2: the four bytes that ROMs of one build have in common, from the engine and the network.
mkrom.py rom OUT DIGIT PART ID: a partner ROM of 16 KB: the prefix of an extension ROM, the mark CSCHESS with DIGIT and the ID, and PART.

The engine (15.75 KB) stands behind the first 256 bytes. A half of the network fills its ROM; the 16 bytes that prefix and mark need lie in a row
of equal bytes at its start, and the program puts them back from the next ones."""
import sys
import zlib

kind, out, *a = sys.argv[1:]
if kind == "id":
    data = b"".join(open(f, "rb").read() for f in a)
    open(out, "wb").write(zlib.crc32(data).to_bytes(4, "little"))
else:
    digit, part, ident = a[0], open(a[1], "rb").read(), open(a[2], "rb").read()
    head = bytes([2, 1, 0, 2]) + b"CSCHESS" + digit.encode() + ident
    assert len(head) == 16 and len(ident) == 4
    if len(part) == 0x4000:
        assert part[:16] == part[16:32] == part[:1] * 16, "the network's first bytes are not all the same"
        rom = head + part[16:]
    else:
        assert len(part) == 0x3F00
        rom = head.ljust(256, b"\xff") + part
    assert len(rom) == 0x4000
    open(out, "wb").write(rom)
