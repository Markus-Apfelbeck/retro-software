#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
"""ladder.py -- how far apart are the levels?

    ladder.py play  --match build/match --engine build/simon-now.so --openings FILE --out DIR
                    [--levels 0:20] [--pairs 200] [--nodes 36000] [--jobs 8] [--extra "level=..,.."]
    ladder.py table DIR

`play` lets every level meet its neighbour and its next but one, each match on openings of its
own. `table` puts one number on every level such that all matches together are explained best
(least squares on the measured differences, each weighted by its error) and prints what is left
over. Neighbours alone would not do: small errors would add up along the ladder unseen, and
strength need not add up at all (A beats B, B beats C, C holds A). The next-but-one matches test
exactly that, and the column "sum" shows it.

The numbers are differences between Simon's levels. They are not a rating of any federation.
"""
import argparse, json, math, pathlib, re, subprocess, sys


def elo(score):
    score = min(max(score, 1e-3), 1 - 1e-3)
    return 400 * math.log10(score / (1 - score))


def read(path):
    """Score of A, its standard error by pairs, and how the games ended."""
    pairs, ends, plies = {}, {}, 0
    with open(path) as f:
        head = json.loads(f.readline())["match"]
        for line in f:
            g = json.loads(line)
            pairs.setdefault(g["pair"], []).append(g["score"])
            ends[g["end"]] = ends.get(g["end"], 0) + 1
            plies += g["plies"]
    scores = [sum(p) / 2 for p in pairs.values() if len(p) == 2]
    n = len(scores)
    mean = sum(scores) / n
    # the same half pseudo-pairs as tools/stats.c, so that a clean sweep keeps an error bar
    var = (sum((s - mean) ** 2 for s in scores) + 0.5 * sum((x - mean) ** 2 for x in (0, .5, 1))) / (n + 1.5)
    return head, n, mean, math.sqrt(var / n), ends, plies / (2 * n)


def play(o):
    low, high = map(int, o.levels.split(":"))
    out = pathlib.Path(o.out)
    out.mkdir(parents=True, exist_ok=True)
    first = o.first
    for gap in (1, 2):
        for a in range(low + gap, high + 1):
            b = a - gap
            name = out / f"{a:02d}-{b:02d}.jsonl"
            common = f"nodes={o.nodes}" + (f",{o.extra}" if o.extra else "")
            command = [o.match, "-a", f"lib:{o.engine},level={a},{common}", "-b", f"lib:{o.engine},level={b},{common}",
                       "-o", o.openings, "-f", str(first), "-n", str(o.pairs), "-j", str(o.jobs), "-g", str(name)]
            r = subprocess.run(command, capture_output=True, text=True)
            if r.returncode:
                sys.exit(f"match {a}-{b} failed:\n{r.stdout[-800:]}{r.stderr[-800:]}")
            print(next(l for l in r.stdout.splitlines() if l.startswith("RESULT")).replace("RESULT", f"{a:2d} - {b:2d}"), flush=True)
            first += o.pairs


def solve(a, b):
    """Gaussian elimination with pivots; the systems here have about twenty unknowns."""
    n = len(b)
    m = [row[:] + [v] for row, v in zip(a, b)]
    for i in range(n):
        p = max(range(i, n), key=lambda r: abs(m[r][i]))
        m[i], m[p] = m[p], m[i]
        for r in range(n):
            if r != i:
                f = m[r][i] / m[i][i]
                m[r] = [x - f * y for x, y in zip(m[r], m[i])]
    return [m[i][n] / m[i][i] for i in range(n)]


def table(o):
    found = []
    for path in sorted(pathlib.Path(o.out).glob("*-*.jsonl")):
        a, b = map(int, re.match(r"(\d+)-(\d+)", path.name).groups())
        _, n, s, se, ends, plies = read(path)
        found.append((a, b, n, s, elo(s), (elo(s + se) - elo(s - se)) / 2, ends, plies))
    levels = sorted({x for f in found for x in f[:2]})
    index = {l: i - 1 for i, l in enumerate(levels)}          # the lowest level is the zero
    size = len(levels) - 1
    lhs, rhs = [[0.0] * size for _ in range(size)], [0.0] * size
    for a, b, _, _, d, err, _, _ in found:
        w = 1 / max(err, 1) ** 2
        for i, si in ((index[a], 1), (index[b], -1)):
            if i < 0:
                continue
            rhs[i] += w * si * d
            for j, sj in ((index[a], 1), (index[b], -1)):
                if j >= 0:
                    lhs[i][j] += w * si * sj
    value = [0.0] + solve(lhs, rhs)
    step = {(f[0], f[1]): f for f in found}
    print("level  number  step   over the neighbour   over the next but one   sum of steps   plies  draws")
    for i, l in enumerate(levels):
        text = f"{l:5d}  {value[i]:6.0f}"
        if i:
            text += f"  {value[i] - value[i - 1]:4.0f}"
            f = step.get((l, levels[i - 1]))
            if f:
                draws = 1 - f[6].get("checkmate", 0) / sum(f[6].values())
                text += f"   {100 * f[3]:5.1f} % {f[4]:+5.0f} ±{1.96 * f[5]:3.0f}"
                g = step.get((l, levels[i - 2])) if i > 1 else None
                h = step.get((levels[i - 1], levels[i - 2])) if i > 1 else None
                text += f"   {100 * g[3]:5.1f} % {g[4]:+5.0f} ±{1.96 * g[5]:3.0f}   {f[4] + h[4]:+11.0f}  " if g and h else " " * 39
                text += f"   {f[7]:5.0f}  {100 * draws:4.0f} %"
        print(text)


p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument("what", choices=("play", "table"))
p.add_argument("dir", nargs="?")
p.add_argument("--out")
p.add_argument("--match", default="build/match")
p.add_argument("--engine", default="build/simon-now.so")
p.add_argument("--openings")
p.add_argument("--levels", default="0:20")
p.add_argument("--pairs", type=int, default=200)
p.add_argument("--first", type=int, default=0)
p.add_argument("--nodes", type=int, default=36000)
p.add_argument("--jobs", type=int, default=1)
p.add_argument("--extra", default="")
o = p.parse_args()
o.out = o.dir or o.out
play(o) if o.what == "play" else table(o)
