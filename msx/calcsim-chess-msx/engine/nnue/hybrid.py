#!/usr/bin/env python3
"""hybrid.py: train and judge a residual network on top of Xaver's hand evaluation (axis D, 18 Dec 2026).

    hybrid.py DATA EVALS OUTDIR [--hidden 8] [--epochs 60] [--seed 20261218]

DATA:  fen|sf_cp|sf_depth|result|source per line (sf_cp for the side to move, result white's: 1, 0.5, 0).
EVALS: one integer per line, the engine's EVAL of the same FEN for the side to move (chessmsxh eval).
OUTDIR receives net.npz (float), netq.json (the integer form), report.json and report.txt.

The model. y = h + s n(x), where h is the hand evaluation for the side to move, s = +1 with white to move and -1
with black, and n is the network's value from white's view: 1024 one-hot inputs indexed as the Z80 indexes its
weight rows (type x 128 + the 0x88 square OR 8 for a black piece; the 768 used ones are 6 types x 2 colours x 64
squares), H hidden units, a clipped ReLU [0, 1], one linear output. p = sigma(K y / 400), sigma(x) = 1/(1 + 10^-x).
K is fitted for the hand evaluation alone on the training games and kept for the hybrid, so the network has to earn
its improvement and cannot rescale the hand evaluation's score.

The integer form (the routine net.asm runs; tools/netref.py computes it). First-layer weights and biases int16 at
127 per 1.0: a_i = b_i + the sum of the active weights (int16); c_i = a_i clamped to 0 .. 255 (the high byte zero:
the low byte is the index); the activation's clip at 127 and the output weight folded into one 8-bit table per unit,
U_i[c] = round(v_i min(c, 127) / 127) + 128 (|v_i| <= 127); the network's value n = b2 + sum_i (U_i[c_i] - 128).
No multiply anywhere: the Z80 has none, and the folded table makes the output H loads and adds whatever the
activation's shape.

Sources: Y. Nasu, "Efficiently Updatable Neural-Network-based Evaluation Functions for Computer Shogi" (2018), for
the incrementally updated first layer; P. Osterlund's tuning method for the Texel engine (Chess Programming Wiki,
"Texel's Tuning Method") for the logistic fit of K; D. P. Kingma, J. Ba, "Adam: A Method for Stochastic
Optimization" (2015) for the optimiser.
"""
import argparse
import hashlib
import json
import math
import os

import numpy as np

CODE = {"P": 1, "N": 2, "K": 3, "B": 5, "R": 6, "Q": 7}
NF = 1024
PAD = NF            # the zero row for padding
QA = 127            # 1.0 of a first-layer value; also the clamp's top index
TRAIN_LAM = None    # the label the network is fitted to (None: the judged label); --train-lam
WMAX = 60.0         # |w| bound in training (int16 at QA: |a| stays far inside 32767 / 127)
VMAX = 127.0        # |v| bound: the 8-bit tables


def feats(fen):
    """The active input indices of a FEN (white's view), and s (+1 white to move, -1 black)."""
    board, stm = fen.split()[:2]
    out = []
    r, f = 7, 0
    for ch in board:
        if ch == "/":
            r, f = r - 1, 0
        elif ch.isdigit():
            f += int(ch)
        else:
            code = CODE[ch.upper()] | (0 if ch.isupper() else 8)
            sq = r * 16 + f
            out.append((code & 7) * 128 + (sq | (code & 8)))
            f += 1
    return out, (1 if stm == "w" else -1)


def sig(x):
    return 1.0 / (1.0 + np.power(10.0, -x))


def kl(t, p):
    p = np.clip(p, 1e-12, 1 - 1e-12)
    a = np.where(t > 0, t * np.log(np.clip(t, 1e-12, 1) / p), 0.0)
    b = np.where(t < 1, (1 - t) * np.log(np.clip(1 - t, 1e-12, 1) / (1 - p)), 0.0)
    return float(np.mean(a + b))


def split_of(src):
    return int(hashlib.sha256(("d2-20261218:" + src).encode()).hexdigest(), 16) % 10


def load(data, evals, extra=None, xevals=None):
    """d2b: with EXTRA, DATA is training data only (part 9) and EXTRA's games are split by the d2b salt."""
    rows = [l.rstrip("\n").split("|") for l in open(data)]
    ev = [int(x) for x in open(evals)]
    nmain = len(rows)
    if extra:
        rows += [l.rstrip("\n").split("|") for l in open(extra)]
        ev += [int(x) for x in open(xevals)]
    assert len(rows) == len(ev), (len(rows), len(ev))
    idx = np.full((len(rows), 32), PAD, dtype=np.int64)
    s = np.zeros(len(rows))
    for i, r in enumerate(rows):
        fs, s[i] = feats(r[0])
        idx[i, :len(fs)] = fs
    sf = np.array([float(r[1]) for r in rows])
    res_w = np.array([float(r[3]) for r in rows])
    res = np.where(s > 0, res_w, 1 - res_w)
    part = np.array([split_of(r[4]) for r in rows])
    if extra:
        part[:nmain] = 9
        part[nmain:] = [int(hashlib.sha256(("d2b-20261218:" + r[4]).encode()).hexdigest(), 16) % 10 for r in rows[nmain:]]
    return dict(fen=[r[0] for r in rows], idx=idx, s=s, h=np.array(ev, dtype=float), sf=sf, res=res, part=part)


def label(d, lam):
    return lam * sig(d["sf"] / 400) + (1 - lam) * d["res"]


def fit_k(h, t):
    best = None
    for k in np.arange(0.30, 3.0001, 0.01):
        e = kl(t, sig(k * h / 400))
        if best is None or e < best[1]:
            best = (round(float(k), 2), e)
    return best[0]


def forward(P, idx):
    a = P["b1"] + P["W1"][idx].sum(1)
    z = np.clip(a, 0, 1)
    return a, z, P["b2"] + z @ P["v"]


def train(d, tr, va, K, H, epochs, seed, lam, lr0=2e-3, l2=1e-5):
    rng = np.random.default_rng(seed)
    P = {"W1": np.zeros((NF + 1, H)), "b1": np.full(H, 0.5), "v": rng.normal(0, 1, H), "b2": np.zeros(1)}
    P["W1"][:NF] = rng.normal(0, 0.05, (NF, H))
    m = {k: np.zeros_like(x) for k, x in P.items()}
    v2 = {k: np.zeros_like(x) for k, x in P.items()}
    t_all = label(d, lam)
    t_fit = label(d, TRAIN_LAM if TRAIN_LAM is not None else lam)
    lr = {"W1": lr0, "b1": lr0, "v": 250 * lr0, "b2": 250 * lr0}
    b1_, b2_, eps, step = 0.9, 0.999, 1e-8, 0
    c = K * math.log(10) / 400
    best = (None, 1e9, -1)
    hist = []
    for ep in range(epochs):
        order = rng.permutation(tr)
        for j in range(0, len(order), 1024):
            b = order[j:j + 1024]
            idx, s, h, t = d["idx"][b], d["s"][b], d["h"][b], t_fit[b]
            a, z, n = forward(P, idx)
            p = sig(K * (h + s * n) / 400)
            g_y = (p - t) * c / len(b)            # d CE / d y
            g_n = g_y * s
            G = {"b2": np.array([g_n.sum()]), "v": z.T @ g_n}
            g_z = np.outer(g_n, P["v"]) * ((a > 0) & (a < 1))
            G["b1"] = g_z.sum(0)
            gW = np.zeros_like(P["W1"])
            np.add.at(gW, idx, np.repeat(g_z[:, None, :], idx.shape[1], 1))
            gW[PAD] = 0
            gW += l2 * P["W1"]
            G["W1"] = gW
            step += 1
            for k in P:
                m[k] = b1_ * m[k] + (1 - b1_) * G[k]
                v2[k] = b2_ * v2[k] + (1 - b2_) * G[k] ** 2
                mh, vh = m[k] / (1 - b1_ ** step), v2[k] / (1 - b2_ ** step)
                P[k] -= lr[k] * mh / (np.sqrt(vh) + eps)
            P["W1"] = np.clip(P["W1"], -WMAX, WMAX)
            P["v"] = np.clip(P["v"], -VMAX, VMAX)
            P["W1"][PAD] = 0
        _, _, n = forward(P, d["idx"][va])
        e = kl(t_all[va], sig(K * (d["h"][va] + d["s"][va] * n) / 400))
        _, _, ntr = forward(P, d["idx"][tr[:8000]])
        etr = kl(t_all[tr[:8000]], sig(K * (d["h"][tr[:8000]] + d["s"][tr[:8000]] * ntr) / 400))
        e1 = kl(label(d, 1.0)[va], sig(K * (d["h"][va] + d["s"][va] * n) / 400))
        hist.append(e)
        if os.environ.get("HYBRID_TRACE"):
            print(f"epoch {ep}: train {etr:.4f} valid {e:.4f} valid(sf) {e1:.4f} |n| {np.mean(np.abs(n)):.1f}", flush=True)
        if e < best[1]:
            best = ({k: x.copy() for k, x in P.items()}, e, ep)
    return best, hist


def quantise(P):
    W1q = np.rint(P["W1"][:NF] * QA).astype(int)
    assert np.abs(W1q).max() <= 32767
    b1q = np.rint(P["b1"] * QA).astype(int)
    U = [[int(round(float(P["v"][i]) * min(c, QA) / QA)) + 128 for c in range(256)] for i in range(len(P["v"]))]
    assert all(0 <= x <= 255 for u in U for x in u)
    return {"form": "d2b", "QA": QA, "H": len(P["v"]), "W1": W1q.tolist(), "b1": b1q.tolist(), "U": U,
            "b2": int(round(float(P["b2"][0])))}


def int_net(q, idx):
    """The integer network for index rows (PAD entries skipped): the exact value net.asm returns."""
    W1 = np.array(q["W1"] + [[0] * q["H"]], dtype=np.int64)
    a = np.array(q["b1"], dtype=np.int64) + W1[idx].sum(1)
    assert a.min() >= -32768 and a.max() <= 32767
    c = np.clip(a, 0, 255)
    U = np.array(q["U"], dtype=np.int64)
    return q["b2"] + sum(U[i][c[:, i]] - 128 for i in range(q["H"]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data")
    ap.add_argument("evals")
    ap.add_argument("out")
    ap.add_argument("--hidden", type=int, default=8)
    ap.add_argument("--epochs", type=int, default=60)
    ap.add_argument("--seed", type=int, default=20261218)
    ap.add_argument("--lam", type=float, default=0.5)
    ap.add_argument("--lr", type=float, default=2e-3)
    ap.add_argument("--l2", type=float, default=1e-5)
    ap.add_argument("--train-lam", type=float)
    ap.add_argument("--extra", nargs=2, metavar=("DATA", "EVALS"), help="d2b: held-out/validation games from here")
    ap.add_argument("--select", action="store_true", help="validation only: the held-out games are not touched")
    a = ap.parse_args()
    global TRAIN_LAM
    TRAIN_LAM = a.train_lam
    os.makedirs(a.out, exist_ok=True)
    d = load(a.data, a.evals, *(a.extra or [None, None]))
    ho, va = np.where(d["part"] == 0)[0], np.where(d["part"] == 1)[0]
    tr = np.where(d["part"] >= 2)[0]
    t = label(d, a.lam)
    K = fit_k(d["h"][tr], t[tr])
    (P, ve, ep), hist = train(d, tr, va, K, a.hidden, a.epochs, a.seed, a.lam, a.lr, a.l2)
    vhand = kl(t[va], sig(K * d["h"][va] / 400))
    if a.select:
        print(json.dumps({"train_lam": a.train_lam, "lr": a.lr, "l2": a.l2, "train_lam": a.train_lam, "hidden": a.hidden, "K": K, "valid_kl_hand": vhand, "valid_kl_best": ve,
                          "valid_ratio": ve / vhand, "epoch": ep, "hist": [round(x, 4) for x in hist]}))
        return
    np.savez(os.path.join(a.out, "net.npz"), **P, K=K)
    q = quantise(P)
    json.dump(q, open(os.path.join(a.out, "netq.json"), "w"))
    rep = {"positions": len(t), "train": len(tr), "valid": len(va), "heldout": len(ho), "K": K, "lambda": a.lam,
           "hidden": a.hidden, "epoch_chosen": ep, "valid_kl": ve, "valid_kl_hand": vhand, "lr": a.lr, "l2": a.l2, "train_lam": a.train_lam, "valid_hist": hist}
    nf = forward(P, d["idx"][ho])[2]
    nq = int_net(q, d["idx"][ho])
    hh, ss = d["h"][ho], d["s"][ho]
    for lam in (a.lam, 1.0, 0.0):
        tl = label(d, lam)[ho]
        rep[f"heldout_kl_hand_lam{lam:g}"] = kl(tl, sig(K * hh / 400))
        rep[f"heldout_kl_float_lam{lam:g}"] = kl(tl, sig(K * (hh + ss * nf) / 400))
        rep[f"heldout_kl_int_lam{lam:g}"] = kl(tl, sig(K * (hh + ss * nq) / 400))
    r = rep[f"heldout_kl_int_lam{a.lam:g}"] / rep[f"heldout_kl_hand_lam{a.lam:g}"]
    rep["ratio_int_over_hand"] = r
    rep["pass"] = bool(r <= 0.97)
    rep["int_minus_float_cp"] = {"mean_abs": float(np.mean(np.abs(nq - nf))), "max_abs": float(np.max(np.abs(nq - nf)))}
    rep["net_cp_heldout"] = {"min": int(nq.min()), "max": int(nq.max()), "mean_abs": float(np.mean(np.abs(nq)))}
    json.dump(rep, open(os.path.join(a.out, "report.json"), "w"), indent=1)
    print(json.dumps({k: v for k, v in rep.items() if k != "valid_hist"}, indent=1))


if __name__ == "__main__":
    main()
