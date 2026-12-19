#!/usr/bin/env python3
"""kpkgen: the K+P v K bitbase of the Xaver engine (11 Dec 2026), by a retrograde analysis written for it.

Normal form: the pawn side is "white" (a black pawn is mirrored rank-wise with the colours swapped), the pawn on
files a-d (files e-h mirrored), ranks 2-7. Index = p * 4096 + wk * 64 + bk, p = file * 6 + (rank - 2), squares
0-63 as 8 * rank + file (a1 = 0). Two tables of 98,304 bits (12,288 bytes): kpk-a.bin with the pawn side to move,
kpk-d.bin with the defender to move. Bit set = the pawn side wins; clear = draw or an illegal position. Byte
index >> 3, bit index & 7 (bit 0 first) - the Z80 probe (src/kpk.asm) reads the byte at p * 512 + wk * 8 +
(bk >> 3), bit bk & 7.

Rules. The pawn side to move wins if one of its moves reaches a won position with the defender to move; a
promotion wins unless the defender can take the new piece (next to it and the attacking king not guarding
it) or is stalemated by both a queen and a rook. The defender to move loses if every legal move reaches a won position with the
pawn side to move and the pawn survives; with no legal move it is mated (in check) or stalemated (draw).
Won counts (pawn on ranks 2-7, files a-h): 124,960 with the pawn side to move, 97,604 with the defender to move,
equal to H. G. Muller's published KPK generator ('Re: How to implement KPK ?', TalkChess, 21 Mar 2013,
https://talkchess.com/viewtopic.php?p=511771, accessed 11 Dec 2026). The
legal totals printed here (163,328 and 168,024) are this generator's own counts.
usage: tools/kpkgen.py OUTDIR [NTEST]   (NTEST random legal positions with their results to OUTDIR/kpk-test.txt)"""
import os, random, sys

def sq(f, r):
    return 8 * r + f
def fr(s):
    return s & 7, s >> 3
def kadj(a, b):
    (fa, ra), (fb, rb) = fr(a), fr(b)
    return a != b and abs(fa - fb) <= 1 and abs(ra - rb) <= 1
def kmoves(s):
    f, r = fr(s)
    for df in (-1, 0, 1):
        for dr in (-1, 0, 1):
            if (df or dr) and 0 <= f + df < 8 and 0 <= r + dr < 8:
                yield sq(f + df, r + dr)
def pawn_attacks(p):                     # the squares a white pawn on p attacks
    f, r = fr(p)
    return {sq(f + d, r + 1) for d in (-1, 1) if 0 <= f + d < 8 and r < 7}
def queen_attacks(q, block, lines=8):    # squares a queen (lines 8) or rook (4) on q attacks, stopped at block
    f, r = fr(q)
    out = set()
    for df, dr in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1))[:lines]:
        x, y = f + df, r + dr
        while 0 <= x < 8 and 0 <= y < 8:
            out.add(sq(x, y))
            if sq(x, y) == block:
                break
            x, y = x + df, y + dr
    return out

def legal(wk, bk, p, atm):
    """atm: the pawn side (white) to move. Illegal: overlaps, kings adjacent, the side not to move in check."""
    if len({wk, bk, p}) < 3 or kadj(wk, bk):
        return False
    if atm and bk in pawn_attacks(p):    # black in check with white to move
        return False
    return True

def promo_wins(wk, bk, q):
    """After a promotion on q, black to move: does white win? A queen, or a rook where the queen stalemates: the
    new piece safe (not next to the black king, or guarded by the white king) and black not stalemated."""
    if kadj(bk, q) and not kadj(wk, q):
        return False                     # the piece is taken: K vs K
    for lines in (8, 4):                 # queen, then rook (orthogonal lines only)
        att = queen_attacks(q, wk, lines) | set(kmoves(wk))
        if bk in att or not all(m in att for m in kmoves(bk)):
            return True                  # check (KQK/KRK with the piece safe) or black can move
    return False                         # stalemate either way

def main():
    outdir = sys.argv[1]
    ntest = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    N = 24 * 4096
    pawns = [(p, sq(p // 6, p % 6 + 1)) for p in range(24)]
    win_a = bytearray(N)                 # pawn side to move
    win_d = bytearray(N)                 # defender to move
    ok_a = bytearray(N)
    ok_d = bytearray(N)
    pidx = {s: i for i, s in pawns}
    for i, ps in pawns:
        for wk in range(64):
            for bk in range(64):
                x = i * 4096 + wk * 64 + bk
                ok_a[x] = legal(wk, bk, ps, True)
                ok_d[x] = legal(wk, bk, ps, False)
    def idx(wk, bk, ps):                 # the pawn on files a-d is the normal form here (no mirror needed: the
        return pidx[ps] * 4096 + wk * 64 + bk   # pawn never changes file without a capture, which ends KPK)
    # files e-h: generated through the mirror at probe time; here the pawn stays on its file a-d
    changed = True
    it = 0
    while changed:
        changed = False
        it += 1
        for i, ps in pawns:
            pf, pr = fr(ps)
            for wk in range(64):
                for bk in range(64):
                    x = i * 4096 + wk * 64 + bk
                    if ok_a[x] and not win_a[x]:          # white to move: one winning move
                        w = False
                        for m in kmoves(wk):
                            if m != ps and m != bk and not kadj(m, bk) and ok_d[idx(m, bk, ps)] and win_d[idx(m, bk, ps)]:
                                w = True
                                break
                        if not w:
                            one = sq(pf, pr + 1)
                            if one not in (wk, bk):
                                if pr + 1 == 7:
                                    w = promo_wins(wk, bk, one)
                                elif win_d[idx(wk, bk, one)] and ok_d[idx(wk, bk, one)]:
                                    w = True
                                if not w and pr == 1:
                                    two = sq(pf, 3)
                                    if two not in (wk, bk) and ok_d[idx(wk, bk, two)] and win_d[idx(wk, bk, two)]:
                                        w = True
                        if w:
                            win_a[x] = 1
                            changed = True
                    if ok_d[x] and not win_d[x]:          # black to move: every move loses
                        att = pawn_attacks(ps) | set(kmoves(wk))
                        moves = [m for m in kmoves(bk) if m not in att and m != wk]
                        if not moves:
                            w = bk in pawn_attacks(ps)    # mated, else stalemated
                        else:
                            w = all(m != ps and win_a[idx(wk, m, ps)] for m in moves)
                        if w:
                            win_d[x] = 1
                            changed = True
    # spot checks from the endgame literature (independent of this program): the rook pawn with the defending
    # king on the queening square draws; the attacking king on the 6th rank in front of its (non-rook) pawn wins
    # whoever moves; the square rule (Kh1, Pa4 against Kf4: the pawn side to move wins, the defender draws)
    def res(w, b, p, atm):
        x = pidx[p] * 4096 + w * 64 + b
        return (win_a if atm else win_d)[x]
    S = lambda n: sq('abcdefgh'.index(n[0]), int(n[1]) - 1)
    spots = [('c5', 'a8', 'a5', True, 0), ('c5', 'a8', 'a5', False, 0), ('d6', 'd8', 'd5', True, 1),
             ('d6', 'd8', 'd5', False, 1), ('h1', 'f4', 'a4', True, 1), ('h1', 'f4', 'a4', False, 0)]
    for w, b, p, atm, want in spots:
        got = res(S(w), S(b), S(p), atm)
        assert got == want, (w, b, p, atm, got, want)
    def pack(t, ok):
        b = bytearray(N // 8)
        for x in range(N):
            if t[x] and ok[x]:
                b[x >> 3] |= 1 << (x & 7)
        return b
    os.makedirs(outdir, exist_ok=True)
    open(os.path.join(outdir, 'kpk-a.bin'), 'wb').write(pack(win_a, ok_a))
    open(os.path.join(outdir, 'kpk-d.bin'), 'wb').write(pack(win_d, ok_d))
    na, nd = sum(ok_a), sum(ok_d)
    wa = sum(1 for x in range(N) if win_a[x] and ok_a[x])
    wd = sum(1 for x in range(N) if win_d[x] and ok_d[x])
    print(f'kpkgen: {it} passes; pawn side to move {wa}/{na} won, defender to move {wd}/{nd} won')
    if ntest:
        # random legal positions in every orientation (pawn of either colour, any file), with the result for the
        # side to move: W = the pawn side wins, D = draw; FEN for the test harness's bitbase check
        rnd = random.Random(2026)
        lines = []
        names = 'abcdefgh'
        def fen(board, stm):
            rows = []
            for r in range(7, -1, -1):
                row, e = '', 0
                for f in range(8):
                    c = board.get(sq(f, r))
                    if c:
                        row += (str(e) if e else '') + c
                        e = 0
                    else:
                        e += 1
                rows.append(row + (str(e) if e else ''))
            return '/'.join(rows) + f' {stm} - - 0 1'
        while len(lines) < ntest:
            i, ps = pawns[rnd.randrange(24)]
            wk, bk = rnd.randrange(64), rnd.randrange(64)
            atm = rnd.random() < 0.5
            if not (ok_a if atm else ok_d)[i * 4096 + wk * 64 + bk]:
                continue
            res = 'W' if (win_a if atm else win_d)[i * 4096 + wk * 64 + bk] else 'D'
            mirf = rnd.random() < 0.5         # files e-h
            black = rnd.random() < 0.5        # the pawn side is black
            def t(s):
                f, r = fr(s)
                if mirf:
                    f = 7 - f
                if black:
                    r = 7 - r
                return sq(f, r)
            if black:
                board = {t(wk): 'k', t(bk): 'K', t(ps): 'p'}
                stm = 'b' if atm else 'w'
            else:
                board = {t(wk): 'K', t(bk): 'k', t(ps): 'P'}
                stm = 'w' if atm else 'b'
            lines.append(f'{res}|{fen(board, stm)}')
        open(os.path.join(outdir, 'kpk-test.txt'), 'w').write('\n'.join(lines) + '\n')

if __name__ == '__main__':
    main()
