#!/usr/bin/env python3
"""texel_refit: a further fit of Willi's evaluation weights on several million positions.

  python3 tools/texel_refit.py OUT BINARY DUMP [DUMP ...] [--lambdas L,L] [--free-structure]
      DUMP     prefixes of tools/texel_dump.c's files
      BINARY   a light build of the program; "BINARY texeldump weights" gives the starting weights
      OUT      OUT.weights ("i name value", as texeldump prints them) and OUT.json (the errors)

The method is tools/texel.py's (the logistic link, the squared error, the L2 penalty toward the starting weights,
L-BFGS-B, every tenth block of 1,000 positions for validation, material and mop-up held). Two things differ: the
passer-king term enters as an offset, and the data stay in single precision, which lets several million positions fit in
memory. The error is also given for each dump, so that a gain on one kind of game cannot hide a loss on another.

Our own code, MIT licence.
"""
import argparse, json, math, subprocess, sys, time
import numpy as np, scipy.sparse as sp
from scipy.optimize import minimize
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('binary'); ap.add_argument('dumps', nargs='+')
ap.add_argument('--free-structure', action='store_true'); ap.add_argument('--lambdas', default='1e-9,1e-8,1e-7'); ap.add_argument('--maxiter', type=int, default=300)
x = ap.parse_args(); t0 = time.time()
rows = [l.split() for l in subprocess.run([x.binary, 'texeldump', 'weights'], capture_output=True, text=True, check=True).stdout.splitlines()]
names = [r[1] for r in rows]; P = len(names) - 1
w0 = np.array([float(r[2]) for r in rows])
struct = np.array([n.startswith(('connected', 'backward')) for n in names]); w0[struct] = 0   # off in the released engine
hold = np.array([n.startswith(('material_', 'mop_', 'mobility', 'rook7', 'queen7', 'outpost', 'pawn_threat')) for n in names])
free = ~hold & (x.free_structure | ~struct)
dt = np.dtype([('r', 'f4'), ('off', 'f4'), ('t', 'f4'), ('ph', 'i4'), ('n', 'i4')])
Rs, Os, Ts, blocks, src = [], [], [], [], []
for k, p in enumerate(x.dumps):
    d = np.fromfile(p + '.pos', dtype=dt); n = len(d)
    ip = np.concatenate([[0], np.cumsum(d['n'], dtype=np.int64)])
    m = sp.csr_matrix((np.fromfile(p + '.val', 'f4'), np.fromfile(p + '.idx', 'u2').astype(np.int32), ip), shape=(n, P))
    blocks.append(m); Rs.append(d['r']); Os.append(d['off']); Ts.append(d['t']); src.append(np.full(n, k, 'i1'))
X = sp.vstack(blocks, format='csr') if len(blocks) > 1 else blocks[0]; del blocks
R, O, T, S = (np.concatenate(v) for v in (Rs, Os, Ts, src)); N = len(R)
val = (np.arange(N) // 1000) % 10 == 9
Xt, Xv = X[~val], X[val]; del X
print(f'{N} positions, {int(free.sum())} free weights; {time.time()-t0:.0f} s', flush=True)
def score(M, o, t, w): return M @ w[:P].astype('f4') + o + t * np.float32(w[P])
def mse(K, e, r): return float(np.mean((r - 1 / (1 + np.exp(-K * math.log(10) / 400 * e.astype('f8')))) ** 2))
def fitk(e, r):
    g = (math.sqrt(5) - 1) / 2; a, b = .1, 5.
    while b - a > 1e-3:
        c, d = b - g * (b - a), a + g * (b - a)
        if mse(c, e, r) < mse(d, e, r): b = d
        else: a = c
    return (a + b) / 2
rt, ot, tt, rv, ov, tv, sv = R[~val], O[~val], T[~val], R[val], O[val], T[val], S[val]
e0 = score(Xt, ot, tt, w0); K = fitk(e0, rt); ev0 = score(Xv, ov, tv, w0)
rep = {'positions': N, 'K': K, 'base': [mse(K, e0, rt), mse(K, ev0, rv)], 'fits': {}}
print(f'K {K:.4f}; released weights: train {rep["base"][0]:.6f} validation {rep["base"][1]:.6f}', flush=True)
XtT = Xt.T.tocsr(); c = K * math.log(10) / 400; nt = len(rt); best = None
def f(w, lam):
    e = score(Xt, ot, tt, w); s = 1 / (1 + np.exp(-np.float32(c) * e)); d = s - rt
    q = (d * s * (1 - s)).astype('f4')
    gr = np.empty(P + 1); gr[:P] = XtT @ q; gr[P] = float(np.dot(q.astype('f8'), tt)); gr *= 2 * c / nt
    return float(np.mean(d.astype('f8') ** 2)) + lam * float(np.sum((w - w0) ** 2)), gr + 2 * lam * (w - w0)
bnd = [(-2000, 2000) if fr else (v, v) for v, fr in zip(w0, free)]
for lam in [float(v) for v in x.lambdas.split(',')]:
    r = minimize(f, w0.copy(), args=(lam,), jac=True, method='L-BFGS-B', bounds=bnd, options={'maxiter': x.maxiter, 'maxcor': 20, 'ftol': 1e-10, 'gtol': 1e-9})
    wi = np.round(r.x); ev = score(Xv, ov, tv, wi); mv = mse(K, ev, rv)
    by = {x.dumps[k]: [round(mse(K, ev0[sv == k], rv[sv == k]), 6), round(mse(K, ev[sv == k], rv[sv == k]), 6)] for k in range(len(x.dumps))}
    rep['fits'][str(lam)] = {'validation': mv, 'iterations': int(r.nit), 'by_source': by}
    print(f'lambda {lam:g}: validation {mv:.6f} ({r.nit} it.) by source {by}; {time.time()-t0:.0f} s', flush=True)
    if best is None or mv < best[0]: best = (mv, lam, wi)
mv, lam, wi = best; rep['chosen'] = lam
open(x.out + '.weights', 'w').write(''.join(f'{i} {n} {int(v)}\n' for i, (n, v) in enumerate(zip(names, wi))))
json.dump(rep, open(x.out + '.json', 'w'), indent=1)
mvd = sorted(((abs(a - b), n, int(b), int(a)) for a, b, n in zip(wi, w0, names)), reverse=True)[:25]
print('chosen', lam, 'largest moves', [(n, b, a) for _, n, b, a in mvd])
print('scalars', [(n, int(b), int(a)) for n, b, a in zip(names, w0, wi) if 'pst' not in n and 'material' not in n and a != b])
