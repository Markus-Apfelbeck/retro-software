#!/usr/bin/env python3
"""rtimage.py SRC SYM DATA OUT.img: the bank image of FRTB (src/rtb.asm): ten table sets and the filling routine.

SRC is the engine's source folder, SYM the symbols of the build the image is for, DATA data/rtlean2.txt. A square of a set is stored as
a byte above its piece's base. rtfill.asm adds the terms to these bytes; that no sum leaves 0..255 is proved here square by
square, from the sum of all positive and of all negative weights that can apply there. Assembles rtfill.asm in a folder of its
own and needs sjasmplus, as build.sh does.

An image for a build with FVD8 (the symbol RTVD8; a build without the symbol counts as one with FVD8) is written only if
tools/stepbound.py proves FVD8's step bound for it; a term the bound does not know fails the proof. Without the bound a
move whose step left -128..127 would change the score by 256 centipawns in silence (21 December 2026: a reach term put
17.5 % of the roots of a sample past it and cost a screen, found only by its result)."""
import os
import re
import subprocess
import sys
import tempfile

PIECES, SETS, PLAIN = "PNKBRQ", 10, 9


def read(path):
    """the terms {name: (middle, end)} and the sets {(set, piece, phase): 64 values}"""
    term, table, at = {}, {}, None
    for line in open(path):
        f = line.split()
        if not f or f[0] == "#":
            continue
        if f[0] == "term":
            term[f[1]] = int(f[2]), int(f[3])
        elif f[0] == "set":
            at = table.setdefault((int(f[1]), PIECES.index(f[2]), ("middle", "end").index(f[3])), [])
        else:
            at.extend(map(int, f))
    assert len(table) == SETS * 12 and all(len(v) == 64 for v in table.values()), "ten sets of twelve tables wanted"
    return term, table


def reach(term):
    """[piece][phase][square]: the sums of the negative and of the positive weights that can apply there"""
    lo, hi = ([[[0] * 64 for _ in (0, 1)] for _ in PIECES] for _ in (0, 1))

    def may(piece, name, ranks=range(8), times=1):
        for phase, v in enumerate(term[name]):
            for sq in range(64):
                if sq >> 3 in ranks:
                    (hi if v > 0 else lo)[PIECES.index(piece)][phase][sq] += v * times

    for n in ("ISOLATED", "DOUBLED", "CHAIN", "PHALANX"):
        may("P", n)
    may("P", "BACKWARD", range(6))
    for r in range(1, 7):
        may("P", f"PASSED{r + 1}", [r])
    for p in "NB":
        may(p, "DEF_" + p)
        may(p, "OUT_" + p, range(3, 6))
    for n in ("KING_OPEN", "KING_EHALF"):
        may("K", n, times=3)
    for n in ("BAD_BISHOP", "GOOD_BISHOP"):
        may("B", n, times=8)
    for n in ("ROOK_OPEN", "ROOK_HALF", "ROOK_PASSER", "ROOK_KFILE"):
        may("R", n)
    may("R", "ROOK7", [6])
    if "MOB" in term:                   # FRTM: W_MOB a square of reach, at most the reach on a board without pawns
        for p, steps, ray in (("N", KNIGHT, False), ("B", DIAG, True), ("R", LINE, True), ("Q", DIAG + LINE, True)):
            for sq in range(64):
                for phase, v in enumerate(term["MOB"]):
                    (hi if v > 0 else lo)[PIECES.index(p)][phase][sq] += v * empty_reach(sq, steps, ray)
    return lo, hi


KNIGHT = [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)]
DIAG = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
LINE = [(0, 1), (0, -1), (1, 0), (-1, 0)]


def empty_reach(sq, steps, ray):
    """the squares a piece on sq reaches on an empty board"""
    n = 0
    for dr, df in steps:
        r, f = sq >> 3, sq & 7
        while True:
            r, f = r + dr, f + df
            if not (0 <= r < 8 and 0 <= f < 8):
                break
            n += 1
            if not ray:
                break
    return n


def image(term, table):
    """the sets as bytes, and the base [piece][phase] each table is stored above"""
    lo, hi = reach(term)
    base = [[0, 0] for _ in PIECES]
    for p in range(6):
        for ph in (0, 1):
            sums = [v + d[p][ph][q] for s in range(PLAIN) for q, v in enumerate(table[s, p, ph]) for d in (lo, hi)] + table[PLAIN, p, ph]
            base[p][ph] = min(sums)
            assert max(sums) - min(sums) <= 255, f"{PIECES[p]}: a sum could leave the byte"
    return bytes(v - base[p][ph] for s in range(SETS) for p in range(6) for ph in (0, 1) for v in table[s, p, ph]), base


def routine(src, sym, term, base):
    """rtfill.asm assembled for the build whose symbols are `sym`, padded to the blocks the engine copies"""
    words = [b for pair in base for b in pair]
    weights = "RBASE: DW " + ", ".join(map(str, words)) + "\n DW " + ", ".join(str(-b - 255) for b in words) + "\n"
    weights += "".join(f"W_{n}: DB {m}, {e}\n" for n, (m, e) in term.items() if not n.startswith("PASSED"))
    weights += "W_PASSED: DB " + ", ".join(f"{term[f'PASSED{r}'][0]}, {term[f'PASSED{r}'][1]}" for r in range(2, 8)) + "\n"
    with tempfile.TemporaryDirectory() as d:
        build = os.path.join(d, "build")
        os.mkdir(build)
        with open(os.path.join(build, "rtsyms.inc"), "w") as f:
            f.writelines(f"{n} EQU {sym[n]}\n" for n in ("RTNEW", "RTTAB", "RTRUN", "RTSRC", "RTCPY", "MVLIM", "VTH", "VT2H"))
            f.write(f"RTMOB EQU {sym.get('RTMOB', 0)}\n")
        with open(os.path.join(build, "rtweights.inc"), "w") as f:
            f.write(weights)
        r = subprocess.run(["sjasmplus", "--nologo", "-I" + src, os.path.join(src, "rtfill.asm")], cwd=build, capture_output=True, text=True)
        if "Errors: 0," not in r.stdout + r.stderr:
            sys.exit(r.stdout + r.stderr)
        code = open(os.path.join(build, "rtfill.bin"), "rb").read()
    size = sym["RTBLKS"] * 64
    assert len(code) <= size, f"rtfill.asm: {len(code)} bytes, room for {size}"
    return code.ljust(size, b"\0")


def main(src, symfile, data, out):
    sym = {m[1]: int(m[2], 16) for m in (re.match(r"(\w+): EQU 0x([0-9A-Fa-f]+)", x) for x in open(symfile)) if m}
    term, table = read(data)
    assert ("MOB" in term) == bool(sym.get("RTMOB", 0)), "the reach term (MOB) and the build's FRTM go together"
    sets, base = image(term, table)
    tmp = out + ".unproved"
    with open(tmp, "wb") as f:
        f.write(sets + routine(os.path.abspath(src), sym, term, base))
    if sym.get("RTVD8", 1):
        r = subprocess.run([sys.executable, "-B", os.path.join(os.path.dirname(os.path.abspath(__file__)), "stepbound.py"), "-",
                            symfile, "--image", tmp, data], capture_output=True, text=True)
        if r.returncode:
            os.remove(tmp)
            sys.exit(f"{out}: not written, FVD8's step bound is not proved for it\n{r.stdout}{r.stderr}")
    os.replace(tmp, out)
    print(f"{out}: {os.path.getsize(out)} bytes")


if __name__ == "__main__":
    main(*sys.argv[1:5])
