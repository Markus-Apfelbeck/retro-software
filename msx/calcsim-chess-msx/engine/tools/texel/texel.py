#!/usr/bin/env python3
"""texel.py - Texel-style tuning [1] of Xaver's tapered evaluation (material, piece-square tables, passed pawns).

  texel.py feat POS.txt BASE.asm OUT.npz      positions (mkpos.py) -> sparse features against the base set
  texel.py fit OUT.npz BASE.asm --lam L --reg R --steps N --out SET.asm [--report REPORT.json]
  texel.py score OUT.npz BASE.asm SET.asm...  held-out and training loss of sets against the game results

The evaluation is linear in the tuned values once the phase is fixed: with q = min(phase, 24) div 3,
  e = sum over the pieces of +-(q/8 (material_mg + pst_mg) + (8-q)/8 (material_eg + pst_eg)) + PPEV + MUEV,
which is EVAL without its floors (at most 1 centipawn apart) and without the 50-move term (a function of the score,
not of the position's features; it is left as it is). The tuned values: the middle- and end-game material of N, B, R,
Q (the pawn's 100 is the scale), every square of the three pages that a piece can stand on (pawns on ranks 2-7), and
PPVE's ranks 2-7: 782 numbers, 758 of them live.

Loss (classic Texel): the mean squared difference between sigmoid(e / S) and the label, where S is fitted first on
the base set against the game results and then kept. Label: the game's result (white's view), or for positions that
Stockfish 19 scored (a black box: the 18 Dec project decision allows its evaluations as labels) the blend
lam sigmoid(sf / Ssf) + (1 - lam) result, Ssf fitted on the training positions' results. An L2 pull toward the base
set (weight R, per centipawn squared) keeps rarely seen squares where they were. Adam, full batch.

Held-out: 10 % of the games by a hash of their group (the opening line of a self-play record; the game file of a
labelled position), never seen by the fit. The report gives the held-out loss against the GAME RESULTS for the base
and the tuned set (the criterion that chooses lam and R), and against the blended labels.

The exported set is rounded to integers, the square values clipped to signed bytes, and the middle-game material
kept in the order N < B < R < Q that the quiescence's victim rank (tables.asm QRK) assumes.

[1] P. Ostermann (2014), "Texel's Tuning Method", Chess Programming Wiki,
    https://www.chessprogramming.org/Texel%27s_Tuning_Method"""
import argparse
import hashlib
import json
import os
import sys

import chess
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import xeval  # noqa: E402

PAGES = ("PSTDAT", "KPST", "PST2")
MATS = ("VALN", "VALB", "VALR", "VALQ", "VALNE", "VALBE", "VALRE", "VALQE")
NP = 3 * 256 + len(MATS) + 6          # pages, material, PPVE ranks 2-7
IMAT = 768
IPP = 768 + len(MATS)


def theta_of(s):
    t = np.zeros(NP)
    for k, p in enumerate(PAGES):
        t[256 * k:256 * k + 256] = s.pages[p]
    for k, m in enumerate(MATS):
        t[IMAT + k] = s.vals[m]
    t[IPP:IPP + 6] = s.ppve[1:7]
    return t


def set_of(t, base):
    pages = {p: [int(v) for v in np.clip(np.rint(t[256 * k:256 * k + 256]), -128, 127)] for k, p in enumerate(PAGES)}
    vals = dict(base.vals)
    for k, m in enumerate(MATS):
        vals[m] = int(np.rint(t[IMAT + k]))
    for a, b in (("VALN", "VALB"), ("VALB", "VALR"), ("VALR", "VALQ")):
        if vals[a] >= vals[b]:
            vals[a] = vals[b] - 1
    ppve = [0] + [int(v) for v in np.clip(np.rint(t[IPP:IPP + 6]), 0, 255)] + [0]
    return xeval.PstSet(vals, pages, ppve)


def group_holdout(gid):
    g = gid.split(":")[0] if gid.startswith("L") else gid
    return int(hashlib.sha256(g.encode()).hexdigest()[:8], 16) % 10 == 0


def feat(a):
    base = xeval.PstSet.read(a.base)
    rows, cols, vals = [], [], []
    const, res, sf, hold = [], [], [], []
    pidx = {p: k for k, p in enumerate(PAGES)}
    midx = {m: IMAT + k for k, m in enumerate(MATS)}
    i = 0
    for line in open(a.pos):
        f = line.rstrip("\n").split("|")
        if len(f) < 4:
            continue
        b = chess.Board(f[0])
        p = sum(xeval.PHW[pc.piece_type] for pc in b.piece_map().values())
        q = min(p, 24) // 3
        wm, we = q / 8.0, (8 - q) / 8.0
        c = 0.0
        acc = {}
        for sq, pc in b.piece_map().items():
            w = pc.color == chess.WHITE
            sg = 1.0 if w else -1.0
            x = xeval.x88(sq, w)
            for (page, col), wt in zip(xeval.PIECE_COL[pc.piece_type], (wm, we)):
                j = 256 * pidx[page] + col + x
                acc[j] = acc.get(j, 0.0) + sg * wt
            if pc.piece_type == chess.PAWN:
                c += sg * base.vals["VALP"]
            elif pc.piece_type != chess.KING:
                for name, wt in ((xeval.MAT_MG[pc.piece_type], wm), (xeval.MAT_EG[pc.piece_type], we)):
                    acc[midx[name]] = acc.get(midx[name], 0.0) + sg * wt
        if xeval.is_endgame(b):
            if b.pieces(chess.PAWN, True) or b.pieces(chess.PAWN, False):
                for r, n in enumerate(xeval.ppev_counts(b)):
                    if n and 1 <= r <= 6:
                        acc[IPP + r - 1] = acc.get(IPP + r - 1, 0.0) + n
            c += xeval.muev(b)
        for j, v in acc.items():
            if v:
                rows.append(i)
                cols.append(j)
                vals.append(v)
        const.append(c)
        res.append(float(f[1]))
        sf.append(np.nan if f[2] == "-" else float(f[2]))
        hold.append(group_holdout(f[3]))
        i += 1
    np.savez_compressed(a.out, rows=np.array(rows, np.int32), cols=np.array(cols, np.int32),
                        vals=np.array(vals, np.float32), const=np.array(const), res=np.array(res),
                        sf=np.array(sf), hold=np.array(hold))
    print(f"{a.out}: {i} positions, {len(rows)} non-zero features, held out {int(np.sum(hold))}")


def sig(x):
    return 1.0 / (1.0 + np.exp(-x))


def fit_scale(e, y, s0=200.0):
    """S minimising mean (sigmoid(e/S) - y)^2, by a golden-section search on log S."""
    lo, hi = np.log(20.0), np.log(2000.0)
    g = (np.sqrt(5) - 1) / 2

    def f(ls):
        return np.mean((sig(e / np.exp(ls)) - y) ** 2)
    a, b = lo, hi
    c, d = b - g * (b - a), a + g * (b - a)
    for _ in range(60):
        if f(c) < f(d):
            b = d
        else:
            a = c
        c, d = b - g * (b - a), a + g * (b - a)
    return float(np.exp((a + b) / 2))


def fit(a):
    z = np.load(a.npz)
    # indices as intp: bincount would otherwise convert (and allocate) 6 M of them twice a step
    rows, cols, vals, const = z["rows"].astype(np.intp), z["cols"].astype(np.intp), z["vals"].astype(np.float64), z["const"]
    res, sf, hold = z["res"], z["sf"], z["hold"]
    n = len(res)
    base = xeval.PstSet.read(a.base)
    t0 = theta_of(base)

    buf = np.empty(len(rows))                           # one buffer for the 6 M products (no page faults a step)

    def ev(t):
        np.take(t, cols, out=buf)
        np.multiply(buf, vals, out=buf)
        return np.bincount(rows, weights=buf, minlength=n) + const

    tr = ~hold
    e0 = ev(t0)
    S = fit_scale(e0[tr], res[tr])
    has = ~np.isnan(sf)
    Ssf = fit_scale(np.where(has, sf, 0)[tr & has], res[tr & has])
    y = res.copy()
    y[has] = a.lam * sig(sf[has] / Ssf) + (1 - a.lam) * res[has]
    live = np.zeros(NP, bool)
    live[np.unique(cols[tr[rows]])] = True
    ntr = int(tr.sum())
    w = tr.astype(np.float64) / ntr

    def loss_grad(t):
        e = ev(t)
        p = sig(e / S)
        r = (p - y)
        L = float(np.sum(w * r * r)) + a.reg * float(np.sum((t - t0) ** 2))
        dr = w * 2 * r * p * (1 - p) / S                 # dL/de per position
        np.take(dr, rows, out=buf)
        np.multiply(buf, vals, out=buf)
        g = np.bincount(cols, weights=buf, minlength=NP) + 2 * a.reg * (t - t0)
        g[~live] = 0
        return L, g

    t = t0.copy()
    m = np.zeros(NP)
    v = np.zeros(NP)
    b1, b2, lr = 0.9, 0.999, a.lr
    hist = []
    for k in range(1, a.steps + 1):
        L, g = loss_grad(t)
        m = b1 * m + (1 - b1) * g
        v = b2 * v + (1 - b2) * g * g
        t -= lr * (m / (1 - b1 ** k)) / (np.sqrt(v / (1 - b2 ** k)) + 1e-12)
        if k % 100 == 0 or k == 1:
            hist.append((k, L))
            print(f"step {k} loss {L:.6f}", flush=True)
    s = set_of(t, base)
    t1 = theta_of(s)

    def mse(e, lab, sel):
        return float(np.mean((sig(e[sel] / S) - lab[sel]) ** 2))
    e1 = ev(t1)
    rep = {"positions": n, "train": ntr, "held_out": int(hold.sum()), "S": S, "Ssf": Ssf, "lam": a.lam, "reg": a.reg,
           "steps": a.steps, "lr": a.lr,
           "held_out_result_mse": {"base": mse(e0, res, hold), "tuned": mse(e1, res, hold)},
           "held_out_label_mse": {"base": mse(e0, y, hold), "tuned": mse(e1, y, hold)},
           "train_result_mse": {"base": mse(e0, res, tr), "tuned": mse(e1, res, tr)},
           "held_out_sf_only_result_mse": {"base": mse(e0, res, hold & has), "tuned": mse(e1, res, hold & has)},
           "held_out_games_only_result_mse": {"base": mse(e0, res, hold & ~has), "tuned": mse(e1, res, hold & ~has)},
           "material": {m: s.vals[m] for m in xeval.VALNAMES}, "ppve": s.ppve,
           "mean_abs_square_change": float(np.mean(np.abs(t1[:768] - t0[:768])[live[:768]])),
           "max_abs_square_change": float(np.max(np.abs(t1[:768] - t0[:768])[live[:768]])),
           "clipped": int(np.sum((np.abs(t[:768]) > 127.5) & live[:768]))}
    print(json.dumps(rep, indent=1))
    if a.report:
        json.dump(rep, open(a.report, "w"), indent=1)
    if a.out:
        xeval.write(s, a.out, a.header.split("\n") if a.header else [])
        np.save(a.out + ".theta.npy", t)


def score(a):
    """Held-out and training MSE against the game results of several sets on one feature file (S from the base)."""
    z = np.load(a.npz)
    rows, cols, vals, const = z["rows"].astype(np.intp), z["cols"].astype(np.intp), z["vals"].astype(np.float64), z["const"]
    res, hold, sf = z["res"], z["hold"], z["sf"]
    n = len(res)

    def ev(t):
        return np.bincount(rows, weights=vals * t[cols], minlength=n) + const
    e0 = ev(theta_of(xeval.PstSet.read(a.base)))
    S = fit_scale(e0[~hold], res[~hold])
    has = ~np.isnan(sf)
    for p in [a.base] + a.sets:
        e = ev(theta_of(xeval.PstSet.read(p)))
        m = lambda sel: float(np.mean((sig(e[sel] / S) - res[sel]) ** 2))  # noqa: E731
        print(f"{os.path.basename(p)}: held-out {m(hold):.6f} (scored {m(hold & has):.6f}) train {m(~hold):.6f}")


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    f = sp.add_parser("feat")
    f.add_argument("pos")
    f.add_argument("base")
    f.add_argument("out")
    g = sp.add_parser("fit")
    g.add_argument("npz")
    g.add_argument("base")
    g.add_argument("--lam", type=float, default=0.5)
    g.add_argument("--reg", type=float, default=1e-7)
    g.add_argument("--steps", type=int, default=1500)
    g.add_argument("--lr", type=float, default=0.5)
    g.add_argument("--out")
    g.add_argument("--report")
    g.add_argument("--header", default="")
    h = sp.add_parser("score")
    h.add_argument("npz")
    h.add_argument("base")
    h.add_argument("sets", nargs="+")
    a = ap.parse_args()
    {"feat": feat, "fit": fit, "score": score}[a.cmd](a)


if __name__ == "__main__":
    main()
