#!/usr/bin/env python3
"""texel: fit Willi's evaluation weights to game results (Texel's tuning method).

  python3 tools/texel.py identity BINARY OUT.c
      write eval_tuned.c with the weights BINARY evaluates with (the hand weights): with it,
      TunedEval=true must reproduce the hand evaluation's bench signatures exactly.

  python3 tools/texel.py fit BINARY OUT.c DUMP [DUMP ...] [--lambdas L,L,...] [--report R.json]
                             [--source TEXT] [--weights-out W.txt]
      fit the weights to the quiet positions of the dumps (written by "BINARY texeldump", from
      "BINARY texelgames" games) and write eval_tuned.c. Needs numpy and scipy. The check of the
      written file: a build with it prints W.txt for "texeldump weights TunedEval=true".

The method. Each quiet position p of a self-play game carries the game's result R_p (1, 1/2 or
0 for White). Willi's evaluation is linear in its weights w (eval.c, eval_features()): before the
blend, the middle-game sum is f_mg(p) . w and the end-game sum f_eg(p) . w, and the score is

    e_p(w) = (phase f_mg(p) . w + (24 - phase) f_eg(p) . w) / 24 + T_p tempo,

T_p = +1 with White to move, -1 with Black (from White's side). Texel's tuning method takes the
logistic function of the score as the expected result,

    s_p = 1 / (1 + 10^(-K e_p / 400)),

and minimises the mean squared error E(w) = mean_p (R_p - s_p)^2: first over the scale K alone
with the weights held, then over the weights with K held.[^osterlund] That the result of a game
is a usable, if noisy, target for a static evaluation, and that the evaluation's features are
best combined by a statistical fit and not by hand, is Buro's argument for Logistello's pattern
evaluation, where the same logistic link was fitted to game outcomes.[^buro] The error is a
smooth function of w, and its gradient is one sparse matrix product,

    dE/dw = (2/N) X^T [(s - R) s (1 - s) K ln 10 / 400],

X the N x P matrix of the blended counts. It is minimised by L-BFGS-B,[^lbfgsb] with:

  - an L2 penalty lambda |w - w_hand|^2 that holds a weight near its hand value where the data
    say little (a pawn on a rare square, a passer on the 7th in the middle game). lambda is
    chosen on a validation share of the positions (every tenth block of 1,000 positions, so that
    the positions of one game mostly stay on one side): the candidate values are fitted on the
    rest, and the one with the least validation error is taken;
  - the mop-up weights held fixed (option --hold). They steer the play of a won ending without
    pawns (drive the lone king to the edge) and do not predict its result, which is a win either
    way: a fit is free to give them any value, and the first fit (17 Dec 2026) turned the
    centre-distance weight negative, which would drive the lone king to the centre;
  - the material values held fixed. A piece's material value and the 64 entries of its table
    are collinear (a constant on every square of a table is a change of the piece's value), so
    each phase's table carries the level, and a fitted table may value a piece differently in
    the middle and the end game. Kaufman's measurement of material values from master games
    found exactly such phase- and context-dependent values;[^kaufman]
  - the result rounded to integers, the weights' type; every |weight| at most 2,000, which keeps
    the 16-bit evaluation path (config.h, WILLI_MUL16) and the 68000's 16-bit tables exact.

Weights of terms added after this tool are fitted too: they arrive as further indices of
eval_features() and further fields at the end of EvalWeights, in the same order (the convention
of eval.c). The tool names the fields it knows; any further weight goes, in dump order, after
the tempo bonus, i.e. at the end of the struct.

[^osterlund]: Peter Österlund, "Texel's tuning method" (2014), as published on the chess
  programming wiki; the procedure of Texel 1.03 (2014).
[^buro]: Michael Buro, "Statistical feature combination for the evaluation of game positions",
  Journal of Artificial Intelligence Research 3 (1995), 373-82.
[^lbfgsb]: Richard H. Byrd, Peihuang Lu, Jorge Nocedal and Ciyou Zhu, "A limited memory algorithm
  for bound constrained optimization", SIAM Journal on Scientific Computing 16 (1995), 1190-208;
  the implementation of scipy.optimize.
[^kaufman]: Larry Kaufman, "The evaluation of material imbalances", Chess Life (March 1999).

17 Dec 2026, Willi II. Our own code, MIT licence.
"""
import argparse
import json
import math
import subprocess
import sys
import time

# The fields of EvalWeights (eval.h) in struct order, by their texeldump names; material[0] and
# material[6] (none, king) are 0 and are not weights of the form.
STRUCT = (['material_none', 'material_pawn', 'material_knight', 'material_bishop', 'material_rook',
           'material_queen', 'material_king', 'doubled_mg', 'doubled_eg', 'isolated_mg', 'isolated_eg']
          + ['passed_mg_%d' % r for r in range(8)] + ['passed_eg_%d' % r for r in range(8)]
          + ['bishop_pair_mg', 'bishop_pair_eg', 'rook_open_mg', 'rook_open_eg', 'rook_half_mg',
             'rook_half_eg', 'shield_two', 'shield_none', 'mop_centre', 'mop_kings', 'tempo'])
PIECES = ['pawn', 'knight', 'bishop', 'rook', 'queen']
# The rest of EvalWeights after tempo (eval.h, the Willi II terms), not fitted yet.
TAIL_NOT_FITTED = """    /* Not in this fit: the terms appended after tempo. eval_use_tuned() keeps their hand
     * values; the zeros only complete the initializer. */
    { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, 0, 0,
    { 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0, 0 }, 0, 0, 0, 0, 0, 0, 0,
    { 0, 0 }, { 0, 0 }, 0, 0"""
LIMIT = 2000


def read_weights(binary):
    """[(name, value)] in dump order, the tempo bonus last (texeldump weights)."""
    out = subprocess.run([binary, 'texeldump', 'weights'], capture_output=True, text=True, check=True).stdout
    rows = [l.split() for l in out.splitlines() if l.strip()]
    for k, r in enumerate(rows):
        if int(r[0]) != k:
            raise SystemExit('texeldump weights: index %s on line %d' % (r[0], k))
    if rows[-1][1] != 'tempo':
        raise SystemExit('texeldump weights: no tempo line (a binary older than 17 Dec 2026?)')
    return [(r[1], int(r[2])) for r in rows]


def table(vals, indent='    '):
    lines = []
    for r in range(8):
        lines.append(indent + '    ' + ''.join('%4d,' % v for v in vals[8 * r:8 * r + 8]))
    return '\n'.join(lines)


def emit(weights, path, header):
    """eval_tuned.c for the weights [(name, value)]."""
    w = dict(weights)
    names = [n for n, _ in weights]
    extra = [n for n in names if not n.startswith(('pst_', 'material_')) and n not in STRUCT]
    fields = []
    for n in STRUCT:
        fields.append(w.get(n, 0) if n.startswith('material_') else w[n])
    fields += [w[n] for n in extra]
    for n, v in weights:
        if abs(v) > LIMIT:
            raise SystemExit('%s = %d: beyond +-%d' % (n, v, LIMIT))
    o = ['/*', ' * eval_tuned.c -- Willi: the Texel-fitted weights behind the TunedEval option.',
         ' * Written by tools/texel.py; do not edit by hand. Our own code, MIT licence.', ' *']
    o += [(' * ' + l).rstrip() for l in header]
    o += [' */', '#include "eval.h"', '',
          '/* EvalWeights in struct order (eval.h): material[7]; doubled, isolated (mg, eg); passed mg[8],',
          ' * eg[8]; bishop pair, rook open, rook half-open (mg, eg); shield two, none; mop-up centre,',
          ' * kings; tempo%s. */' % ('; ' + ', '.join(extra) if extra else ''),
          'const EvalWeights eval_tuned_weights = {']
    o.append('    { %s },' % ', '.join(str(v) for v in fields[0:7]))
    o.append('    %s,' % ', '.join(str(v) for v in fields[7:11]))
    o.append('    { %s },' % ', '.join(str(v) for v in fields[11:19]))
    o.append('    { %s },' % ', '.join(str(v) for v in fields[19:27]))
    rest = fields[27:]
    o.append('    %s,' % ', '.join(str(v) for v in rest))
    # The fields of eval.h after tempo that this fit did not cover: zeros that complete the
    # initializer (eval_use_tuned() keeps their hand values; Willi II, 18 Dec 2026).
    # (A fit with such terms writes them here instead and needs its own tail.)
    if extra:
        raise SystemExit('terms after tempo in the fit (%s): eval_tuned.c and eval_use_tuned() '
                         'take only the fields up to tempo so far' % ', '.join(extra))
    o += TAIL_NOT_FITTED.splitlines()
    o += ['};', '', 'const short eval_tuned_pst[2][5][64] = {']
    for ph in ('mg', 'eg'):
        o.append('  {  /* %s */' % ph)
        for p in PIECES:
            o.append('    {  /* %s %s */' % (p, ph))
            o.append(table([w['pst_%s_%s_%d' % (ph, p, i)] for i in range(64)], '    '))
            o.append('    },')
        o.append('  },')
    o += ['};', '', 'const short eval_tuned_king[2][64] = {']
    for ph in ('mg', 'eg'):
        o.append('    {  /* king %s */' % ph)
        o.append(table([w['pst_king_%s_%d' % (ph, i)] for i in range(64)], ''))
        o.append('    },')
    o += ['};', '']
    with open(path, 'w') as f:
        f.write('\n'.join(o))


def load(paths, nparams):
    """The dumps as (R, X csr N x (P+1), the last column the tempo sign), in file order. The
    triplets are gathered in blocks of 100,000 positions and packed into arrays, so that the
    Python lists stay small (two million positions of about 90 counts each would take tens of
    gigabytes as Python integers)."""
    import numpy as np
    import scipy.sparse as sp
    res, parts = [], []
    rows, cols, vals = [], [], []

    def pack():
        parts.append((np.asarray(rows, dtype=np.int64), np.asarray(cols, dtype=np.int32),
                      np.asarray(vals, dtype=np.float64)))
        del rows[:], cols[:], vals[:]

    n = 0
    for path in paths:
        with open(path) as f:
            for line in f:
                head, fm, fe = line.rstrip('\n').split('|')
                r, ph, t = head.split()
                ph = int(ph)
                a, b = ph / 24.0, (24 - ph) / 24.0
                acc = {}
                if fm:
                    for tok in fm.split(' '):
                        i, c = tok.split(':')
                        acc[int(i)] = a * int(c)
                if fe:
                    for tok in fe.split(' '):
                        i, c = tok.split(':')
                        i = int(i)
                        acc[i] = acc.get(i, 0.0) + b * int(c)
                acc[nparams] = float(t)
                for i, v in acc.items():
                    if v:
                        rows.append(n)
                        cols.append(i)
                        vals.append(v)
                res.append(float(r))
                n += 1
                if n % 100000 == 0:
                    pack()
    pack()
    X = sp.csr_matrix((np.concatenate([p[2] for p in parts]), (np.concatenate([p[0] for p in parts]),
                       np.concatenate([p[1] for p in parts]))), shape=(n, nparams + 1))
    return np.asarray(res), X


def mse(K, X, R, w):
    import numpy as np
    e = X @ w
    s = 1.0 / (1.0 + np.power(10.0, -K * e / 400.0))
    return float(np.mean((R - s) ** 2))


def fit_k(X, R, w):
    """K minimising the error with the weights held: a golden-section search on [0.1, 5]."""
    g = (math.sqrt(5) - 1) / 2
    a, b = 0.1, 5.0
    c, d = b - g * (b - a), a + g * (b - a)
    fc, fd = mse(c, X, R, w), mse(d, X, R, w)
    while b - a > 1e-4:
        if fc < fd:
            b, d, fd = d, c, fc
            c = b - g * (b - a)
            fc = mse(c, X, R, w)
        else:
            a, c, fc = c, d, fd
            d = a + g * (b - a)
            fd = mse(d, X, R, w)
    return (a + b) / 2


def fit_w(K, X, R, w0, free, lam, maxiter):
    import numpy as np
    from scipy.optimize import minimize
    N = X.shape[0]
    Xt = X.T.tocsr()
    c = K * math.log(10) / 400.0

    def f(w):
        e = X @ w
        s = 1.0 / (1.0 + np.exp(-c * e))
        d = s - R
        loss = float(np.mean(d * d)) + lam * float(np.sum((w - w0) ** 2))
        grad = (2.0 / N) * (Xt @ (d * s * (1.0 - s) * c)) + 2.0 * lam * (w - w0)
        return loss, grad

    bounds = [(-LIMIT, LIMIT) if fr else (v, v) for v, fr in zip(w0, free)]
    r = minimize(f, w0.copy(), jac=True, method='L-BFGS-B', bounds=bounds,
                 options={'maxiter': maxiter, 'maxcor': 20, 'ftol': 1e-15, 'gtol': 1e-12})
    return r.x, r


def cmd_fit(a):
    import numpy as np
    t0 = time.time()
    weights = read_weights(a.binary)
    names = [n for n, _ in weights]
    P = len(weights) - 1
    w0 = np.asarray([v for _, v in weights], dtype=np.float64)
    free = np.asarray([not n.startswith(tuple(a.hold)) for n in names])
    R, X = load(a.dumps, P)
    N = X.shape[0]
    blk = np.arange(N) // 1000
    val = blk % 10 == 9
    Xt, Rt, Xv, Rv = X[~val], R[~val], X[val], R[val]
    print('%d positions (%d train, %d validation), %d weights (%d free); %.0f s' %
          (N, Xt.shape[0], Xv.shape[0], P + 1, int(free.sum()), time.time() - t0), flush=True)
    K = fit_k(Xt, Rt, w0)
    rep = {'positions': int(N), 'train': int(Xt.shape[0]), 'validation': int(Xv.shape[0]), 'K': K,
           'hand': {'train_mse': mse(K, Xt, Rt, w0), 'validation_mse': mse(K, Xv, Rv, w0)}, 'lambdas': {}}
    print('K %.4f; hand weights: train %.6f, validation %.6f' % (K, rep['hand']['train_mse'],
          rep['hand']['validation_mse']), flush=True)
    best = None
    for lam in a.lambdas:
        w, r = fit_w(K, Xt, Rt, w0, free, lam, a.maxiter)
        wi = np.round(w)
        rv = mse(K, Xv, Rv, wi)
        rep['lambdas'][str(lam)] = {'train_mse': mse(K, Xt, Rt, wi), 'validation_mse': rv,
                                    'iterations': int(r.nit), 'converged': bool(r.success)}
        print('lambda %g: train %.6f, validation %.6f (%d iterations, %s); %.0f s' %
              (lam, rep['lambdas'][str(lam)]['train_mse'], rv, r.nit, r.message, time.time() - t0), flush=True)
        if best is None or rv < best[0]:
            best = (rv, lam, wi)
    rv, lam, wi = best
    # the final weights: the chosen lambda's fit on the training share or, with --refit, on all
    # positions; K re-fitted for the report
    it = rep['lambdas'][str(lam)]['iterations']
    if a.refit:
        w, r = fit_w(K, X, R, w0, free, lam, a.maxiter)
        wi, it = np.round(w), int(r.nit)
    rep['chosen'] = {'lambda': lam, 'refit_on_all': bool(a.refit), 'all_mse_hand': mse(K, X, R, w0),
                     'all_mse_fit': mse(K, X, R, wi), 'K_refit': fit_k(X, R, wi), 'iterations': it}
    moved = sorted(((abs(wi[i] - w0[i]), names[i], int(w0[i]), int(wi[i])) for i in range(P + 1)), reverse=True)
    rep['largest_moves'] = [{'name': n, 'hand': h, 'fit': f} for _, n, h, f in moved[:40]]
    print('chosen lambda %g: all positions %.6f -> %.6f; %.0f s' % (lam, rep['chosen']['all_mse_hand'],
          rep['chosen']['all_mse_fit'], time.time() - t0), flush=True)
    fitted = [(n, int(v)) for n, v in zip(names, wi)]
    header = ['FIT: Texel\'s method (tools/texel.py) on %d quiet positions of self-play games;' % N,
              'K = %.4f; L2 toward the hand weights, lambda = %g (chosen on a validation tenth%s);' %
              (K, lam, '' if a.refit else ', fitted on the other nine tenths'),
              'mean squared error %.6f with the hand weights, %.6f fitted (all positions).' %
              (rep['chosen']['all_mse_hand'], rep['chosen']['all_mse_fit'])]
    if a.source:
        header += ['Data: ' + a.source]
    emit(fitted, a.out, header)
    if a.weights_out:
        # the form of "texeldump weights": a build with OUT.c and TunedEval=true must print it
        with open(a.weights_out, 'w') as f:
            for i, (n, v) in enumerate(fitted):
                f.write('%d %s %d\n' % (i, n, v))
    if a.report:
        with open(a.report, 'w') as f:
            json.dump(rep, f, indent=1)
    print('wrote %s' % a.out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('identity')
    p.add_argument('binary')
    p.add_argument('out')
    p = sub.add_parser('fit')
    p.add_argument('binary')
    p.add_argument('out')
    p.add_argument('dumps', nargs='+')
    p.add_argument('--lambdas', type=lambda s: [float(x) for x in s.split(',')], default=[0.0, 1e-9, 1e-8, 1e-7])
    p.add_argument('--maxiter', type=int, default=500)
    p.add_argument('--refit', action='store_true', help='fit the chosen lambda again on all positions')
    p.add_argument('--hold', type=lambda s: s.split(','), default=['material_', 'mop_'],
                   help='name prefixes of weights held at their hand values (default material_,mop_)')
    p.add_argument('--report')
    p.add_argument('--source', default='')
    p.add_argument('--weights-out', help='the fitted weights as texeldump prints them (a check of OUT.c)')
    a = ap.parse_args()
    if a.cmd == 'identity':
        emit(read_weights(a.binary), a.out,
             ['IDENTITY: the hand weights of eval.c, unchanged (no fit). With these, TunedEval=true',
              'must give the hand evaluation\'s bench signatures exactly.'])
    else:
        cmd_fit(a)


if __name__ == '__main__':
    sys.exit(main())
