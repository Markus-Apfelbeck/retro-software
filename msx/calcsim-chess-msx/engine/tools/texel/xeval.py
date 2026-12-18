#!/usr/bin/env python3
"""xeval.py - an exact Python model of Xaver's static evaluation (EVAL with FTP, FPP, FMU, FHM; makemove.asm),
and the reader and writer of a tapered piece-square set (src/pst-tNN.asm).

The model follows the Z80 code step by step, so that its integer result equals the engine's for every position:

  mg  = sum over the non-king pieces of +-(material + middle-game square value) + Kmg(white) - Kmg(black)
  eg  = the same with the end-game set and the kings' end-game table
  p   = the phase, N + B + 2 R + 4 Q of both sides (PHWT), q = min(p, 24) div 3
  RV  = eg + floor((mg - eg) q / 8), computed as EVAL computes it (one to three arithmetic shifts, the
        mirror identity for q = 5..7), so every floor is the Z80's
  then, when SETEND finds an end game (each side without a queen, or a queen and at most one minor piece):
        the passed pawns (PPEV, table PPVE by relative rank) and the mop-up (MUEV, pawnless endings);
  then the 50-move pressure (HMEV, threshold 150, 2 a half-move), and the sign of the side to move.

Black's pieces read the table at the square mirrored by rank (sq XOR 70h in the 0x88 layout). The set's data:
material values VALP VALN VALB VALR VALQ (middle game) and VALNE VALBE VALRE VALQE (end game; the pawn's VALP is
shared), and three 256-byte pages in 0x88 row order (16 bytes a row, two 8-square tables side by side):
  PSTDAT  pawn (00h + sq) | knight (08h + sq), bishop (80h + sq) | rook (88h + sq)       middle game
  KPST    queen (00h + sq) | king (08h + sq), king end game (80h + sq) | queen end game (88h + sq)
  PST2    pawn (00h + sq) | knight (08h + sq), bishop (80h + sq) | rook (88h + sq)       end game
PPVE (8 unsigned bytes, the passed-pawn bonus by relative rank) lives in makemove.asm; a set may carry its own.

Used by the Texel tuner (texel.py) and by the export gate (gate.py), which compares this model with the engine's
EVAL through the emulator on every position of a file."""
import re

import chess

PIECE_COL = {  # python-chess type -> (page, column) for (middle game, end game); kings have no material
    chess.PAWN: (("PSTDAT", 0x00), ("PST2", 0x00)),
    chess.KNIGHT: (("PSTDAT", 0x08), ("PST2", 0x08)),
    chess.BISHOP: (("PSTDAT", 0x80), ("PST2", 0x80)),
    chess.ROOK: (("PSTDAT", 0x88), ("PST2", 0x88)),
    chess.QUEEN: (("KPST", 0x00), ("KPST", 0x88)),
    chess.KING: (("KPST", 0x08), ("KPST", 0x80)),
}
MAT_MG = {chess.PAWN: "VALP", chess.KNIGHT: "VALN", chess.BISHOP: "VALB", chess.ROOK: "VALR", chess.QUEEN: "VALQ"}
MAT_EG = {chess.PAWN: "VALP", chess.KNIGHT: "VALNE", chess.BISHOP: "VALBE", chess.ROOK: "VALRE", chess.QUEEN: "VALQE"}
PHW = {chess.PAWN: 0, chess.KNIGHT: 1, chess.BISHOP: 1, chess.ROOK: 2, chess.QUEEN: 4, chess.KING: 0}
PPVE_T11 = [0, 0, 10, 15, 25, 40, 60, 0]
HMT, HMS = 150, 1
EPK1, EPK2 = 16, 8
VALNAMES = ("VALP", "VALN", "VALB", "VALR", "VALQ", "VALNE", "VALBE", "VALRE", "VALQE")


def x88(sq, white):
    """The 0x88 index of a python-chess square from its owner's view (black mirrored by rank)."""
    r, f = chess.square_rank(sq), chess.square_file(sq)
    if not white:
        r = 7 - r
    return 16 * r + f


class PstSet:
    """A tapered set: material values, the three pages (lists of 256 signed ints) and PPVE."""

    def __init__(self, vals, pages, ppve=None):
        self.vals = dict(vals)
        self.pages = {k: list(v) for k, v in pages.items()}
        self.ppve = list(ppve if ppve is not None else PPVE_T11)

    @classmethod
    def read(cls, path):
        vals, pages, cur, ppve = {}, {}, None, None
        for line in open(path):
            m = re.match(r"(VAL[PNBRQ]E?)\s+EQU\s+(-?\d+)", line)
            if m:
                vals[m.group(1)] = int(m.group(2))
                continue
            m = re.match(r"(PSTDAT|KPST|PST2):", line)
            if m:
                cur = m.group(1)
                pages[cur] = []
                continue
            m = re.match(r"PPV([1-6])\s+EQU\s+(\d+)", line)
            if m:
                ppve = ppve or list(PPVE_T11)
                ppve[int(m.group(1))] = int(m.group(2))
                continue
            s = line.split(";")[0].strip()
            if cur and s.startswith("DB"):
                pages[cur] += [int(x) for x in s[2:].split(",")]
        assert set(vals) == set(VALNAMES), vals
        assert all(len(pages[k]) == 256 for k in ("PSTDAT", "KPST", "PST2")), {k: len(v) for k, v in pages.items()}
        return cls(vals, pages, ppve)

    def sqv(self, ptype, sq, white, eg):
        """Material + square value of a piece (owner's view); kings: the king table alone."""
        page, col = PIECE_COL[ptype][1 if eg else 0]
        v = self.pages[page][col + x88(sq, white)]
        if ptype != chess.KING:
            v += self.vals[(MAT_EG if eg else MAT_MG)[ptype]]
        return v


def taper(mg, eg, p):
    """EVAL's blend, every floor as the Z80 takes it (arithmetic shifts of 16-bit values)."""
    if p >= 24:
        return mg
    if p < 15:
        d = mg - eg
        if p < 3:
            return eg
        if p < 6:
            return eg + (d >> 3)
        if p < 9:
            return eg + (d >> 2)
        if p < 12:
            return eg + ((3 * d) >> 3)
        return eg + (d >> 1)
    e = eg - mg
    if p >= 21:
        return mg + (e >> 3)
    if p >= 18:
        return mg + (e >> 2)
    return mg + ((3 * e) >> 3)


def is_endgame(b):
    """SETEND: both sides without a queen, or with a queen and other material (R 5, N/B 3) below 4."""
    for c in (chess.WHITE, chess.BLACK):
        q = len(b.pieces(chess.QUEEN, c))
        other = 5 * len(b.pieces(chess.ROOK, c)) + 3 * (len(b.pieces(chess.KNIGHT, c)) + len(b.pieces(chess.BISHOP, c)))
        if q and other >= 4:
            return False
    return True


def passed(b, sq, white):
    f, r = chess.square_file(sq), chess.square_rank(sq)
    for ff in (f - 1, f, f + 1):
        if not 0 <= ff <= 7:
            continue
        for e in b.pieces(chess.PAWN, not white):
            if chess.square_file(e) == ff and ((chess.square_rank(e) > r) if white else (chess.square_rank(e) < r)):
                return False
    return True


def ppev_counts(b):
    """Passed pawns by relative rank: a list n[r] (white's minus black's), so PPEV = sum n[r] PPVE[r]."""
    n = [0] * 8
    for white in (True, False):
        for sq in b.pieces(chess.PAWN, white):
            if passed(b, sq, white):
                r = chess.square_rank(sq)
                n[r if white else 7 - r] += 1 if white else -1
    return n


def muev(b):
    wp, bp = len(b.pieces(chess.PAWN, True)), len(b.pieces(chess.PAWN, False))
    if wp and bp:
        return 0

    def mat(c):
        return (3 * (len(b.pieces(chess.KNIGHT, c)) + len(b.pieces(chess.BISHOP, c))) + 5 * len(b.pieces(chess.ROOK, c))
                + 9 * len(b.pieces(chess.QUEEN, c))) & 0xFF

    def can(c):
        if b.pieces(chess.ROOK, c) or b.pieces(chess.QUEEN, c):
            return True
        nb = len(b.pieces(chess.BISHOP, c))
        return nb >= 2 or (nb == 1 and len(b.pieces(chess.KNIGHT, c)) > 0)

    def cd(x):
        return x - 4 if x >= 4 else 3 - x

    def bonus(strong, weak):
        c = cd(chess.square_file(weak)) + cd(chess.square_rank(weak))
        dist = abs(chess.square_file(strong) - chess.square_file(weak)) + abs(chess.square_rank(strong) - chess.square_rank(weak))
        return ((c * EPK1) & 0xFF) + (((14 - dist) * EPK2) & 0xFF)

    ma, mb = mat(True), mat(False)
    wk, bk = b.king(True), b.king(False)
    if not bp and can(True) and ma >= mb and ma - mb >= 5:
        return bonus(wk, bk)
    if not wp and can(False) and mb >= ma and mb - ma >= 5:
        return -bonus(bk, wk)
    return 0


def hmev(rv, hmc):
    if hmc == 0:
        return rv
    pen = (hmc << HMS) & 0xFFFF
    if rv >= 0:
        if rv < HMT:
            return rv
        return max(rv - pen, HMT)
    if rv > -HMT:
        return rv
    return min(rv + pen, -HMT)


def parts(b, s):
    """(mg, eg, phase) of a position in white's view."""
    mg = eg = p = 0
    for sq, pc in b.piece_map().items():
        w = pc.color == chess.WHITE
        sg = 1 if w else -1
        mg += sg * s.sqv(pc.piece_type, sq, w, False)
        eg += sg * s.sqv(pc.piece_type, sq, w, True)
        p += PHW[pc.piece_type]
    return mg, eg, p


def evaluate(b, s, hmc=None, white_view=False):
    """EVAL's result (unbiased) for the side to move, or in white's view."""
    mg, eg, p = parts(b, s)
    rv = taper(mg, eg, p)
    if is_endgame(b):
        if b.pieces(chess.PAWN, True) or b.pieces(chess.PAWN, False):
            rv += sum(n * v for n, v in zip(ppev_counts(b), s.ppve))
        rv += muev(b)
    rv = hmev(rv, b.halfmove_clock if hmc is None else hmc)
    if white_view or b.turn == chess.WHITE:
        return rv
    return -rv


def write(s, path, header):
    """A set as assembler source in pst-t11.asm's layout (PPVE's ranks as PPV1..PPV6, read by makemove.asm under TUNED 12)."""
    def rows(page, names):
        out = []
        for r in range(16):
            row = s.pages[page][16 * r:16 * r + 16]
            assert all(-128 <= v <= 127 for v in row), (page, r, row)
            out.append("        DB " + ", ".join(f"{v:4d}" for v in row) + f"   ; {names[r // 8]} rank {r % 8 + 1}")
        return out
    out = [";" + "=" * 78] + [";" + (" " + h if h else "") for h in header] + [";" + "=" * 78]
    out += [f"{k} EQU {s.vals[k]}" for k in VALNAMES]
    out += ["        ORG     PSTPG1", "PSTDAT:"] + rows("PSTDAT", ["P | N", "B | R"])
    out += ["        ASSERT  $ = PSTPG1 + 256", "        ORG     PSTPG2", "KPST:"] + rows("KPST", ["Q | K", "KE2 | QE2"])
    out += ["        ASSERT  $ = PSTPG2 + 256", "        ORG     PSTPG3", "PST2:"] + rows("PST2", ["PE | NE", "BE | RE"])
    out += ["        ASSERT  $ = PSTPG3 + 256"]
    assert s.ppve[0] == 0 and s.ppve[7] == 0 and all(0 <= v <= 255 for v in s.ppve)
    out += ["; the passed-pawn bonus by relative rank 2-7 (PPEV's PPVE under TUNED 12)"]
    out += [f"PPV{r} EQU {s.ppve[r]}" for r in range(1, 7)]
    open(path, "w").write("\n".join(out) + "\n")
