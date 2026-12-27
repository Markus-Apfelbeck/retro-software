#!/usr/bin/env python3
"""nettrain-first.py: the first trainer for the Z80: a network of 4 or 8 sums that corrects a hand-made evaluation.

  nettrain-first.py ROWS.npz OUTDIR [options]

  value = h + s clip(n, -CLIP, CLIP)     h  the hand-made evaluation for the side to move
                                         s  1: White to move, -1: Black
                                         n  the network, from White's view
  forecast = 1 / (1 + 10^(-K value / 400)); K is fitted once, for h alone.
  target = LAM times the teacher's forecast + (1 - LAM) times the game's result.

ROWS.npz has the entries that nettrain-wide.py describes, and three marks a row, on which the options choose:
  endg      an end game by the engine's own rule
  sfquiet   the teacher's best move is no capture and no promotion
  qsquiet   besides, no capture wins material by a simple exchange test
part: 0 held out, 1 validation, 2 to 9 training. The epoch with the least validation error is kept.

OUTDIR/netq.json holds the engine's whole numbers: 8 sums, those beyond --hidden empty; OUTDIR/report.json the recipe and the errors. Needs numpy.

Optimiser: Adam (D. P. Kingma and J. Ba, "Adam: A Method for Stochastic Optimization", ICLR 2015).
SPDX-License-Identifier: MIT"""
import argparse
import json
import math
import os

import numpy as np

QA, WMAX, VMAX = 127, 60.0, 127.0      # 1.0 in whole numbers; bounds of the weights and of the output weights
NF, PAD = 1024, 1024                  # inputs; the input that stands for no man


def sig(x):
    return 1.0 / (1.0 + np.power(10.0, -x))


def kl(t, p):
    """Mean Kullback-Leibler divergence: 0 for a perfect forecast, also where the target lies between 0 and 1."""
    p = np.clip(p, 1e-12, 1 - 1e-12)
    a = np.where(t > 0, t * np.log(np.clip(t, 1e-12, 1) / p), 0.0)
    b = np.where(t < 1, (1 - t) * np.log(np.clip(1 - t, 1e-12, 1) / (1 - p)), 0.0)
    return float(np.mean(a + b))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data")
    ap.add_argument("out")
    ap.add_argument("--hidden", type=int, default=4)
    ap.add_argument("--clip", type=float, default=64)
    ap.add_argument("--lam", type=float, default=0.5, help="the teacher's share of the target")
    ap.add_argument("--mg", action="store_true", help="middle-game rows only")
    ap.add_argument("--bal", type=int, default=0, help="rows with |h| <= BAL only; 0: all")
    ap.add_argument("--quiet", choices=["sf", "qs"], default="sf")
    ap.add_argument("--epochs", type=int, default=12)
    ap.add_argument("--lr", type=float, default=2e-3)
    ap.add_argument("--l2", type=float, default=1e-5)
    ap.add_argument("--seed", type=int, default=20261219)
    ap.add_argument("--max", type=int, default=0)
    a = ap.parse_args()
    z = np.load(a.data)
    keep = z["sfquiet"].astype(bool) & (np.abs(z["sf"]) <= 2000)
    if a.quiet == "qs":
        keep &= z["qsquiet"].astype(bool)
    if a.mg:
        keep &= ~z["endg"].astype(bool)
    if a.bal:
        keep &= np.abs(z["h"]) <= a.bal
    sel = np.flatnonzero(keep)
    if a.max:
        sel = sel[:a.max]
    idx, s, h, sf, res, part = (z[k][sel] for k in ("idx", "s", "h", "sf", "res", "part"))
    idx = idx.astype(np.int64)
    s, h, sf, res = s.astype(float), h.astype(float), sf.astype(float), res.astype(float)
    t = a.lam * sig(sf / 400) + (1 - a.lam) * res
    ho, va, tr = (np.flatnonzero(part == 0), np.flatnonzero(part == 1), np.flatnonzero(part >= 2))
    K = min(np.arange(0.3, 3.0001, 0.01), key=lambda k: kl(t[tr[:200000]], sig(k * h[tr[:200000]] / 400)))
    c = K * math.log(10) / 400
    rng = np.random.default_rng(a.seed)
    H = a.hidden
    P = {"W1": np.zeros((NF + 1, H)), "b1": np.full(H, 0.5), "v": rng.normal(0, 1, H), "b2": np.zeros(1)}
    P["W1"][:NF] = rng.normal(0, 0.05, (NF, H))
    P["W1"][PAD] = 0
    m = {k: np.zeros_like(x) for k, x in P.items()}
    v2 = {k: np.zeros_like(x) for k, x in P.items()}
    lr = {"W1": a.lr, "b1": a.lr, "v": 250 * a.lr, "b2": 250 * a.lr}
    C = a.clip if a.clip > 0 else 1e9

    def fwd(ix):
        A = P["b1"] + P["W1"][ix].sum(1)
        Z = np.clip(A, 0, 1)
        n = P["b2"][0] + Z @ P["v"]
        return A, Z, n

    def loss(rows):
        _, _, n = fwd(idx[rows])
        return kl(t[rows], sig(K * (h[rows] + s[rows] * np.clip(n, -C, C)) / 400))
    hand_va = kl(t[va], sig(K * h[va] / 400))
    best, step, hist = (None, 1e9, -1), 0, []
    for ep in range(a.epochs):
        order = rng.permutation(tr)
        for j in range(0, len(order), 2048):
            b = order[j:j + 2048]
            A, Z, n = fwd(idx[b])
            p = sig(K * (h[b] + s[b] * np.clip(n, -C, C)) / 400)
            g_n = (p - t[b]) * c / len(b) * s[b] * (np.abs(n) < C)
            G = {"b2": np.array([g_n.sum()]), "v": Z.T @ g_n}
            g_z = np.outer(g_n, P["v"]) * ((A > 0) & (A < 1))
            G["b1"] = g_z.sum(0)
            gW = np.zeros_like(P["W1"])
            np.add.at(gW, idx[b], np.repeat(g_z[:, None, :], idx.shape[1], 1))
            gW[PAD] = 0
            gW += a.l2 * P["W1"]
            G["W1"] = gW
            step += 1
            for k in P:
                m[k] = 0.9 * m[k] + 0.1 * G[k]
                v2[k] = 0.999 * v2[k] + 0.001 * G[k] ** 2
                P[k] -= lr[k] * (m[k] / (1 - 0.9 ** step)) / (np.sqrt(v2[k] / (1 - 0.999 ** step)) + 1e-8)
            P["W1"] = np.clip(P["W1"], -WMAX, WMAX)
            P["v"] = np.clip(P["v"], -VMAX, VMAX)
            P["W1"][PAD] = 0
        e = loss(va)
        hist.append(round(e / hand_va, 5))
        print(f"epoch {ep}: valid ratio {e / hand_va:.4f}", flush=True)
        if e < best[1]:
            best = ({k: x.copy() for k, x in P.items()}, e, ep)
    P = best[0]
    # the engine's form: H = 8 units, unused ones empty (zero rows, bias 0, U = 128: no contribution)
    W1q = np.zeros((NF, 8), int)
    W1q[:, :H] = np.rint(P["W1"][:NF] * QA)
    b1q = [int(x) for x in np.rint(P["b1"] * QA)] + [0] * (8 - H)
    U = [[int(round(float(P["v"][i]) * min(cc, QA) / QA)) + 128 for cc in range(256)] for i in range(H)] + [[128] * 256] * (8 - H)
    q = {"form": "d2b", "QA": QA, "H": 8, "W1": W1q.tolist(), "b1": b1q, "U": U, "b2": int(round(float(P["b2"][0]))),
         "clip": int(a.clip), "hidden_used": H}
    os.makedirs(a.out, exist_ok=True)
    json.dump(q, open(os.path.join(a.out, "netq.json"), "w"))
    # integer model on the held-out rows
    W = np.vstack([W1q, np.zeros((1, 8), int)])
    acc = np.array(b1q) + W[idx[ho]].sum(1)
    cc = np.clip(acc, 0, 255)
    nq = q["b2"] + sum(np.array(U[i])[cc[:, i]] - 128 for i in range(8))
    if a.clip > 0:
        nq = np.clip(nq, -a.clip, a.clip)
    rep = {"args": vars(a), "rows": int(len(sel)), "train": int(len(tr)), "valid": int(len(va)), "heldout": int(len(ho)), "K": float(K),
           "epoch": best[2], "valid_ratio": best[1] / hand_va, "hist": hist}
    for lam in (a.lam, 1.0, 0.0):
        tl = lam * sig(sf[ho] / 400) + (1 - lam) * res[ho]
        hk = kl(tl, sig(K * h[ho] / 400))
        rep[f"heldout_ratio_int_lam{lam:g}"] = kl(tl, sig(K * (h[ho] + s[ho] * nq) / 400)) / hk
    rep["n_heldout"] = {"mean_abs": float(np.mean(np.abs(nq))), "min": int(nq.min()), "max": int(nq.max())}
    json.dump(rep, open(os.path.join(a.out, "report.json"), "w"), indent=1)
    print(json.dumps({k: v for k, v in rep.items() if k != "hist"}))


if __name__ == "__main__":
    main()
