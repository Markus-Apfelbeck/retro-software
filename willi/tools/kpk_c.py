#!/usr/bin/env python3
"""Write c/kpk_data.c from the KPK bitbase files of tools/kpkgen.py (the project's own
retrograde analysis, also used by Xaver, the Z80 engine; MIT).

usage: python3 tools/kpk_c.py KPKDIR OUT.c   (KPKDIR holds kpk-a.bin and kpk-d.bin)

The two tables have 24,576 bytes; what is written has 3,496 and is still read directly, so that a machine of 1 MB has the rest for
other things.
  - With the pawn side to move a position is won if one of its moves reaches a won one with the defender to move: a step of the
    king or the pawn. So that table is not kept, but for the pawn on the seventh rank, where the promotion has rules of its own.
  - What is kept, 24 blocks of 512 bytes with the defender to move and 4 with the pawn on the seventh, is cut into strips of 8 bytes:
    the pawn, the defender's rank and the rank of the king with the pawn given, a byte for each file of that king, a bit for each
    file of the defender. Of the 1,792 strips only 213 are different: an index of one byte each, and those.
The C file names both tables' sha256, which must equal the generator's output; tests/kpk_test.c compares every position.
"""
import hashlib
import os
import sys


def array(name, data, kind="unsigned char", width=16):
    lines = ["const %s %s[%d] = {" % (kind, name, len(data))]
    for i in range(0, len(data), width):
        lines.append("    " + ", ".join(("0x%02x" if kind.endswith("char") else "%d") % b for b in data[i:i + width]) + ",")
    lines.append("};")
    return "\n".join(lines)


def main():
    src, out = sys.argv[1], sys.argv[2]
    a = open(os.path.join(src, "kpk-a.bin"), "rb").read()
    d = open(os.path.join(src, "kpk-d.bin"), "rb").read()
    assert len(a) == len(d) == 12288
    blocks = [d[512 * p:512 * p + 512] for p in range(24)] + [a[512 * p:512 * p + 512] for p in (5, 11, 17, 23)]
    strips = [bytes(b[64 * wr + 8 * f + br] for f in range(8)) for b in blocks for br in range(8) for wr in range(8)]
    different = sorted(set(strips))
    assert len(different) <= 256
    text = "\n".join([
        "/*",
        " * kpk_data.c -- Willi: the KPK bitbase, written by tools/kpk_c.py from tools/kpkgen.py's tables (do not edit).",
        " * Normal form: the pawn side is White with the pawn on files a-d; block = file * 6 + rank - 1 (rank 1-6 counted from 0) with",
        " * the defender to move, 24 + file with the pawn side to move and the pawn on the seventh rank; bit bk & 7 of",
        " * kpk_strips[kpk_index[block * 64 + (bk >> 3) * 8 + (wk >> 3)]][wk & 7] set = the pawn side wins. tools/kpk_c.py says why it is so small.",
        " *   kpk-a.bin (pawn side to move)  sha256 %s" % hashlib.sha256(a).hexdigest(),
        " *   kpk-d.bin (defender to move)   sha256 %s" % hashlib.sha256(d).hexdigest(),
        " * Our own data, MIT licence.",
        " */",
        array("kpk_index", [different.index(s) for s in strips]),
        "const unsigned char kpk_strips[%d][8] = {" % len(different)] + [
        "    { " + ", ".join("0x%02x" % v for v in s) + " }," for s in different] + [
        "};",
        ""])
    open(out, "w").write(text)


if __name__ == "__main__":
    main()
