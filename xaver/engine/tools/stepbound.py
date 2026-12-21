#!/usr/bin/env python3
"""stepbound.py CORE.bin CORE.sym [--frtf RTAB.asm | --image IMG DATA]: FVD8's condition, checked at build time.

FVD8 (makemove.asm .mk6, pmk.asm PMDIFF) takes a move's change of SCORE and SCORE2 from the low bytes of the value tables and
extends the sign, so no move may change a value by more than 127. The program exits 1 if one could.

The tables: the engine's own (PSTDAT, PSTPG1 or PSTPG2, PST2); with --frtf also what rtab.asm adds for the root's pawn files
(its RTOPEN, RTHALF, RTKING); with --image the ten sets of a bank image and the terms rtfill.asm adds, with the
weights of rtimage.py's data file. The bound is over every root, not over sample positions: the pawns at the root are arbitrary
sets on ranks 2 to 7, own and enemy independently, enumerated file by file (64 subsets a file) with the contributions OR-ed
as the fill does. A coupling left out can only make the result larger.

Moves: every geometric one of each piece, from white's view (black's pages are the mirror image). Promotions and castling
are left out, as MAKE adds their values with 16 bits. An engine without FVD8 is not bound by the result.
With --image, CORE.bin is not read (tools/rtimage.py passes "-"). A term of the data file that this bound does not know
ends the program with exit 1: an unknown term is never skipped."""
import re, sys
P, N, K, B, R, Q = range(6)
TERMS = ("ROOK_OPEN ROOK_HALF KING_OPEN KING_EHALF DEF_N DEF_B OUT_N OUT_B ISOLATED DOUBLED CHAIN PHALANX BACKWARD ROOK7 "
         "ROOK_PASSER ROOK_KFILE").split()
CANCEL = "BAD_BISHOP GOOD_BISHOP".split()                                         # the same on every square of a colour
W = {n: [(0, 0)] for n in TERMS}; W["PASSED"] = [(0, 0)] * 6
args = sys.argv[1:]
if len(args) < 2 or (len(args) > 2 and args[2] not in ("--frtf", "--image")): sys.exit(__doc__.splitlines()[0])
signed = lambda x: x - 256 if x > 127 else x

def engine_tables(binary, symbols):
    """the plain set from the engine: [piece][phase][8 rank + file]"""
    b = open(binary, "rb").read()
    v = {m[1]: int(m[2], 16) for m in (re.match(r"(\w+): EQU 0x([0-9A-Fa-f]+)", l) for l in open(symbols)) if m}
    org = v["CB"] + 0x100 if "CB" in v else 0x100
    page = lambda a: b[a - org:a - org + 256]
    mg, end = page(v["PSTDAT"]), page(v["PST2"]); king = page(v["PSTPG2"]) if "PSTPG2" in v else page(v["PSTPG1"] + 0x100)
    where = {P: ((mg, 0), (end, 0)), N: ((mg, 8), (end, 8)), K: ((king, 8), (king, 0x80)), B: ((mg, 0x80), (end, 0x80)),
             R: ((mg, 0x88), (end, 0x88)), Q: ((king, 0), (king, 0x88))}
    assert all(len(t) == 256 for x in where.values() for t, _ in x), "a table lies outside the file"
    return [[[signed(t[o + 16 * r + f]) for r in range(8) for f in range(8)] for t, o in where[p]] for p in range(6)]

if "--image" in args:
    img = open(args[3], "rb").read()
    for l in open(args[4]):
        m = re.match(r"term (\w+) (-?\d+) (-?\d+)$", l)
        if m and m[1] not in CANCEL:
            v = int(m[2]), int(m[3]); q = re.match(r"PASSED([2-7])$", m[1])
            if q: W["PASSED"][int(q[1]) - 2] = v
            elif m[1] in W: W[m[1]] = [v]
            else: sys.exit("a term this bound does not know: " + m[1])
    val = lambda s, p, ph, r, f: img[768 * s + 128 * p + 64 * ph + 8 * r + f]
    SETS = [(s, True) for s in range(9)] + [(9, False)]                          # set 9: an end-game root, which adds no terms
else:
    tab = engine_tables(args[0], args[1]); val = lambda s, p, ph, r, f: tab[p][ph][8 * r + f]
    SETS = [(0, False)]
    if "--frtf" in args:
        w = {m[1]: int(m[2]) for m in re.finditer(r"DEFINE (RT\w+) (\d+)", open(args[3]).read())}
        W["ROOK_OPEN"], W["ROOK_HALF"], W["KING_OPEN"] = [(w["RTOPEN"],) * 2], [(w["RTHALF"],) * 2], [(-w["RTKING"],) * 2]
        SETS = [(0, True)]
on = lambda r, f: 0 <= r < 8 and 0 <= f < 8

def ors(files, feat):
    """every OR of feat(file, set of ranks) over the files, the sets of ranks 1-6 being free in each file"""
    st = {0}
    for g in files:
        c = {feat(g, x) for x in range(0, 128, 2)}                                # bit r = a pawn on rank r, r = 1..6
        st = {a | b for a in st for b in c}
    return st

def pawn_terms(r, f, t, u):
    """the attainable (terms at (t, u)) - (terms at (r, f)), both phases"""
    files = sorted({g for c in (f, u) for g in (c - 1, c, c + 1) if 0 <= g < 8})
    def own(g, x):
        o = 0
        for k, (a, c) in enumerate(((r, f), (t, u))):
            if g == c and x >> (a + 1): o |= 1 << (5 * k)                         # DOUBLED: own pawn in front
            if abs(g - c) == 1:
                if x >> a & 1: o |= 2 << (5 * k)                                  # PHALANX
                if a and x >> (a - 1) & 1: o |= 4 << (5 * k)                      # CHAIN
                if x: o |= 8 << (5 * k)                                           # SOWN: one beside it somewhere
                if x & ((2 << a) - 1): o |= 16 << (5 * k)                         # BELOW: beside or behind
        return o
    def opp(g, x):
        o = 0
        for k, (a, c) in enumerate(((r, f), (t, u))):
            if abs(g - c) <= 1 and x >> (a + 1): o |= 1 << (2 * k)                # not FREE
            if abs(g - c) == 1 and x >> (a + 2) & 1: o |= 2 << (2 * k)            # the square in front attacked
        return o
    out = set()
    for o in ors(files, own):
        for p in ors(files, opp):
            d = []
            for ph in (0, 1):
                s = 0
                for k, a in ((0, r), (1, t)):
                    x, y, v = o >> (5 * k), p >> (2 * k), 0
                    if x & 1: v += W["DOUBLED"][0][ph]
                    if x & 2: v += W["PHALANX"][0][ph]
                    if x & 4: v += W["CHAIN"][0][ph]
                    if not x & 8: v += W["ISOLATED"][0][ph]
                    if not y & 1 and 1 <= a <= 6: v += W["PASSED"][a - 1][ph]
                    if a < 6 and x & 8 and not x & 16 and y & 2: v += W["BACKWARD"][0][ph]
                    s += v if k else -v
                d.append(s)
            out.add(tuple(d))
    return out

def minor(n, r):                                                                 # what a knight or bishop can have on rank r
    o = [(0, 0)]
    if r >= 2: o.append(W["DEF_" + n][0])                                         # (own pawns stand on ranks 1-6)
    if 3 <= r <= 5: o.append(tuple(a + b for a, b in zip(W["DEF_" + n][0], W["OUT_" + n][0])))
    return o

def rook_terms(r, f, t, u):
    out = set(); z = lambda n: W[n][0]
    def file_(g, e):                                                             # (terms on rank r, on rank t) of file g
        k = abs(g - e) <= 1
        for n in ("ROOK_OPEN", "ROOK_HALF"):
            v = tuple(z(n)[p] + (z("ROOK_KFILE")[p] if k else 0) for p in (0, 1)); yield v, v
        for a in range(0, 7):                                                    # own pawns; the furthest passed one on rank a (0: none)
            yield tuple(tuple(z("ROOK_PASSER")[p] if a > q else 0 for p in (0, 1)) for q in (r, t))
    for e in range(8):
        for s7 in (0, 1):
            s = [(z("ROOK7")[p] if s7 and t == 6 else 0) - (z("ROOK7")[p] if s7 and r == 6 else 0) for p in (0, 1)]
            if f == u: pairs = [(a, b) for a, b in file_(f, e)]
            else: pairs = [(a, b) for a, _ in file_(f, e) for _, b in file_(u, e)]
            for a, b in pairs: out.add(tuple(b[p] - a[p] + s[p] for p in (0, 1)))
    return out

def king_terms(f, u):
    seen = lambda c: {g for g in (c - 1, c, c + 1) if 0 <= g < 8}
    gain, lose = len(seen(u) - seen(f)), len(seen(f) - seen(u)); out = set()
    for a in range(gain + 1):
        for b in range(gain + 1):
            for c in range(lose + 1):
                for d in range(lose + 1): out.add(tuple((a - c) * W["KING_OPEN"][0][p] + (b - d) * W["KING_EHALF"][0][p] for p in (0, 1)))
    return out

def moves(p, r, f):
    if p == P:
        if 1 <= r <= 5:
            for dr, df in ((1, 0), (1, 1), (1, -1)) + (((2, 0),) if r == 1 else ()):
                if on(r + dr, f + df) and r + dr < 7: yield r + dr, f + df
        return
    o, d = ((0, 1), (0, -1), (1, 0), (-1, 0)), ((1, 1), (1, -1), (-1, 1), (-1, -1))
    if p == N: st, n = [(a, b) for a in (-2, -1, 1, 2) for b in (-2, -1, 1, 2) if abs(a) != abs(b)], 1
    else: st, n = {K: (o + d, 1), B: (d, 7), R: (o, 7), Q: (o + d, 7)}[p]
    for a, b in st:
        for i in range(1, n + 1):
            if on(r + a * i, f + b * i): yield r + a * i, f + b * i

worst = 0
for p, name in enumerate(("pawn", "knight", "king", "bishop", "rook", "queen")):
    best = [(0, ""), (0, "")]
    for r in range(8):
        for f in range(8):
            for t, u in moves(p, r, f):
                if p == P: T = pawn_terms(r, f, t, u)
                elif p in (N, B): T = {tuple(y - x for x, y in zip(a, b)) for a in minor("NB"[p == B], r) for b in minor("NB"[p == B], t)}
                elif p == R: T = rook_terms(r, f, t, u)                           # (a bishop keeps its colour: BAD and GOOD_BISHOP cancel)
                elif p == K: T = king_terms(f, u)
                else: T = {(0, 0)}
                for s, terms in SETS:
                    for ph in (0, 1):
                        d = val(s, p, ph, t, u) - val(s, p, ph, r, f)
                        for x in ([y[ph] for y in T] if terms else [0]):
                            if abs(d + x) > best[ph][0]: best[ph] = (abs(d + x), f"{'abcdefgh'[f]}{r + 1}-{'abcdefgh'[u]}{t + 1} set {s}")
    worst = max(worst, best[0][0], best[1][0]); print(f"{name:7} middle {best[0][0]:3} ({best[0][1]})  end {best[1][0]:3} ({best[1][1]})")
print(f"FVD8's largest step: {worst} of 127", "OK" if worst <= 127 else "TOO LARGE: build with FVD8=0 or change the tables")
sys.exit(worst > 127)
