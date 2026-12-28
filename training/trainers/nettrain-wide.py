#!/usr/bin/env python3
"""nettrain-wide.py: small networks that correct a hand-made evaluation, up to 32 sums, with or without king buckets.

  cc -O3 -march=native -ffast-math -shared -fPIC -o nettrain-wide.so nettrain-wide.c -lm
  nettrain-wide.py ROWS.npz OUTDIR DECAY FORM...        for instance 3e-4 H4 H8k6 H16

Each FORM is trained from SEEDS random starts; the one with the least error on the validation rows is written as OUTDIR/FORM/network.json, in the whole numbers
of the Z80, and OUTDIR/FORM/report.json says what it was chosen from. The held-out rows are read once, for the report.

ROWS.npz holds one entry a position:
  idx   32 inputs: 128 kind + 16 rank + file, + 8 for a Black man; kinds pawn 1, knight 2, king 3, bishop 5, rook 6, queen 7; the men first, then 1024
  s     1: White to move, -1: Black        h    the hand-made evaluation for the side to move, centipawns
  sf    the teacher's score, the same view  res  the game's result, the same view: 0, 0.5 or 1
  part  0 held out, 1 validation, 2 to 9 training; positions of games from one opening must share it, or the error looks smaller than it is
Only quiet middle-game positions belong into the file: the engine asks this network nowhere else.

The target is half the teacher's forecast, half the game's result. One factor for the hand-made evaluation is fitted first, without the network.
Needs numpy.

SPDX-License-Identifier: MIT"""
import ctypes
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
INPUTS = 1024
FORMS = {"H4": (4, 0), "H8": (8, 0), "H8k6": (8, 6), "H16": (16, 0), "H32": (32, 0)}      # sums, king buckets
SEEDS, STEPS, EVERY, BATCH, RATE, LIMIT, SHARE = 5, 4000, 100, 2048, 2e-3, 64.0, 0.5
ONE = 127                                                                                # 1.0 in the engine's whole numbers


def load_library():
    lib = ctypes.CDLL(os.path.join(HERE, "nettrain-wide.so"))
    array, i, f = np.ctypeslib.ndpointer, ctypes.c_int, ctypes.c_float
    lib.fit.argtypes = [array(np.int16), array(np.int8), array(np.float32), array(np.float32), array(np.float32), i, i, f, f, array(np.int32), i,
                        array(np.int32), i, i, i, i, f, f, ctypes.c_uint64, array(np.float32)]
    lib.predict.argtypes = [array(np.int16), array(np.int8), i, i, array(np.float32), i, array(np.float32)]
    return lib


def cross_entropy(target, z):
    return float(np.mean(np.logaddexp(0, z) - z * target))


def entropy(target):
    q = np.clip(target, 1e-12, 1 - 1e-12)
    return float(np.mean(-q * np.log(q) - (1 - q) * np.log(1 - q)))


def king_buckets(idx):
    """Mirrors the files so that White's king stands on e to h. Six buckets: White's king on e or further out, by Black's on a-c, d-e or f-h."""
    x = idx.astype(np.int32)
    real = x < INPUTS

    def king_file(rows, black):
        return np.where(real & (rows >> 7 == 3) & (rows & 8 == black), rows & 7, 0).sum(1)
    mirrored = np.where(real & (king_file(x, 0) < 4)[:, None], x ^ 7, x)
    region = np.array([0, 0, 0, 1, 1, 2, 2, 2])
    return mirrored.astype(np.int16), ((king_file(mirrored, 0) > 4) * 3 + region[king_file(mirrored, 8)]).astype(np.int8)


class Rows:
    def __init__(self, path):
        a = np.load(path)
        self.idx = np.ascontiguousarray(a["idx"]).astype(np.int16)
        self.side, self.hand = a["s"].astype(np.float32), a["h"].astype(np.float32)
        self.forecast = 1 / (1 + np.exp(-math.log(10) * a["sf"].astype(float) / 400))
        self.result = a["res"].astype(float)
        self.target = (SHARE * self.forecast + (1 - SHARE) * self.result).astype(np.float32)
        self.held_out, self.valid = (np.flatnonzero(a["part"] == p).astype(np.int32) for p in (0, 1))
        self.train = np.flatnonzero(a["part"] >= 2).astype(np.int32)
        some = self.train[:200000]
        self.factor = float(min(np.arange(0.3, 3.0001, 0.01), key=lambda k: cross_entropy(self.target[some], k * math.log(10) / 400 * self.hand[some])))
        self.scale = self.factor * math.log(10) / 400
        self.mirrored, self.bucket = king_buckets(self.idx)
        self.no_bucket = np.zeros(len(self.idx), np.int8)

    def view(self, buckets):
        return (self.mirrored, self.bucket) if buckets else (self.idx, self.no_bucket)

    def error(self, rows, n):
        """What is left of the hand-made evaluation's error (1: nothing was won). The target's own entropy, which nothing can remove, is taken off both."""
        t = SHARE * self.forecast[rows] + (1 - SHARE) * self.result[rows]
        least = entropy(t)
        return (cross_entropy(t, self.scale * (self.hand[rows] + self.side[rows] * n[rows])) - least) / (cross_entropy(t, self.scale * self.hand[rows]) - least)


def train(lib, rows, form, seed, decay):
    H, buckets = FORMS[form]
    man, bucket = rows.view(buckets)
    best = np.zeros((1 + buckets) * INPUTS * H + 2 * H + 1, np.float32)
    step = lib.fit(man, bucket, rows.side, rows.hand, rows.target, H, buckets, rows.scale, LIMIT, rows.train, len(rows.train), rows.valid, len(rows.valid),
                   STEPS, EVERY, BATCH, RATE, decay, seed, best)
    if step < 0:
        sys.exit("no memory, or no finite error")
    n = np.zeros(len(man), np.float32)
    lib.predict(man, bucket, H, buckets, best, len(man), n)
    n = np.clip(n, -LIMIT, LIMIT)
    return dict(seed=seed, step=step, valid=rows.error(rows.valid, n), held_out=rows.error(rows.held_out, n), parameters=best)


def in_whole_numbers(form, p):
    """The engine's form: weights of one byte (a bucket's own with the shared ones added in) and one table of 256 bytes for each sum."""
    H, buckets = FORMS[form]
    w = p[:(1 + buckets) * INPUTS * H].reshape(1 + buckets, INPUTS, H).astype(float)
    w = np.rint((w[1:] + w[0] if buckets else w[0]) * ONE)
    start, out, constant = p[-2 * H - 1:-H - 1], p[-H - 1:-1], p[-1]
    clipped = np.minimum(np.arange(256), ONE) / ONE
    net = dict(H=H, W1=np.clip(w, -127, 127).astype(int).tolist(), b1=np.rint(start * ONE).astype(int).tolist(),
               U=(np.rint(out[:, None].astype(float) * clipped) + 128).astype(int).tolist(), b2=int(round(float(constant))), clip=int(LIMIT), bal=0,
               buckets=buckets)
    return net, int((np.abs(w) > 127).sum())


def values(net, idx, bucket):
    w = np.array(net["W1"], np.int32).reshape(max(1, net["buckets"]), INPUTS, net["H"])
    w = np.concatenate([w, np.zeros((w.shape[0], 1, net["H"]), np.int32)], 1)            # input 1024: no man
    sums = np.clip(np.array(net["b1"]) + w[bucket[:, None].astype(int), idx.astype(int)].sum(1), 0, 255)
    n = net["b2"] + sum(np.array(net["U"][i])[sums[:, i]] - 128 for i in range(net["H"]))
    return np.clip(n, -net["clip"], net["clip"])


def main():
    if len(sys.argv) < 5 or not set(sys.argv[4:]) <= set(FORMS):
        sys.exit(__doc__)
    rows, out, decay = Rows(sys.argv[1]), sys.argv[2], float(sys.argv[3])
    lib = load_library()
    for form in sys.argv[4:]:
        runs = [train(lib, rows, form, seed, decay) for seed in range(1, SEEDS + 1)]
        best = min(runs, key=lambda r: r["valid"])
        net, cut = in_whole_numbers(form, best["parameters"])
        man, bucket = rows.view(net["buckets"])
        n = np.zeros(len(man))
        n[rows.held_out] = values(net, man[rows.held_out], bucket[rows.held_out])
        report = dict(form=form, seed=best["seed"], decay=decay, training_rows=len(rows.train), factor=rows.factor, step=best["step"], valid=best["valid"],
                      held_out=best["held_out"], held_out_in_whole_numbers=rows.error(rows.held_out, n), weights_cut_to_a_byte=cut,
                      valid_of_all_seeds=[r["valid"] for r in runs])
        os.makedirs(os.path.join(out, form), exist_ok=True)
        with open(os.path.join(out, form, "network.json"), "w") as f:
            json.dump(net, f)
        with open(os.path.join(out, form, "report.json"), "w") as f:
            json.dump(report, f, indent=1)
        print(json.dumps(report), flush=True)


if __name__ == "__main__":
    main()
