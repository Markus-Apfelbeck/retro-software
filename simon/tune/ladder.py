#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
"""ladder.py -- how far apart are the levels?

    ladder.py play  --match build/match --engine build/simon-now.so --openings FILE --out DIR
                    [--levels 0:20] [--pairs 200] [--nodes 90000] [--jobs 8] [--rows FILE]
    ladder.py table DIR
    ladder.py space DIR --rows FILE [--steps 21]

`play` lets every level meet its neighbour and its next but one, each match on openings of its
own. `table` puts one number on every level such that all matches together are explained best
(least squares on the measured differences, each weighted by its error) and prints what is left
over. Neighbours alone would not do: small errors would add up along the ladder unseen, and
strength need not add up at all (A beats B, B beats C, C holds A). The next-but-one matches test
exactly that, and the column "sum" shows it.

With --rows the levels are the rows of FILE (nodes depth overlook margin restless book, one level
a line) instead of the table built into the engine; the engine must be built for tuning. `space`
then reads such a ladder and prints rows whose strength should rise in even steps, by drawing a
line through the measured ones. What it prints is a proposal: the next ladder has to confirm it.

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


def read_rows(path):
    with open(path) as f:
        return [list(map(int, l.split()[:6])) for l in f if l.strip() and not l.startswith("#")]


def play(o):
    low, high = map(int, o.levels.split(":"))
    rows = read_rows(o.rows) if o.rows else None
    if rows:
        high = min(high, len(rows) - 1) if o.levels != "0:20" else len(rows) - 1

    def player(n):
        # a trial row takes the place of the level with its number
        level = f"level={min(n, 20)},row={'/'.join(map(str, rows[n]))}" if rows else f"level={n}"
        return f"lib:{o.engine},{level},nodes={o.nodes}"

    out = pathlib.Path(o.out)
    out.mkdir(parents=True, exist_ok=True)
    first = o.first
    for gap in (1, 2):
        for a in range(low + gap, high + 1):
            b = a - gap
            name = out / f"{a:02d}-{b:02d}.jsonl"
            command = [o.match, "-a", player(a), "-b", player(b),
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


def measure(o):
    """The matches of a directory and one number for every level."""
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
    return found, levels, [0.0] + solve(lhs, rhs)


def space(o):
    rows = read_rows(o.rows)
    _, levels, value = measure(o)
    rows = [rows[l] for l in levels]
    print(f"# range {value[-1]:.0f}, step {value[-1] / (o.steps - 1):.0f}")
    log = lambda n: math.log(n or 2 * max(r[0] for r in rows))
    for k in range(o.steps):
        want = value[-1] * k / (o.steps - 1)
        i = next((i for i in range(1, len(value)) if value[i] >= want), len(value) - 1)
        a, b = rows[i - 1], rows[i]
        f = min(max((want - value[i - 1]) / ((value[i] - value[i - 1]) or 1), 0), 1)
        if k == o.steps - 1:
            new = rows[-1]
        else:
            new = [round(math.exp(log(a[0]) + f * (log(b[0]) - log(a[0]))), -2)] + [x + f * (y - x) for x, y in zip(a[1:], b[1:])]
            if not a[1] or not b[1]:
                new[1] = a[1] if f < 0.5 else b[1]              # 0 is "no cap", not a small depth
            new[5] = min(new[5], 40)
        print(" ".join(str(round(x)) for x in new))


def table(o):
    found, levels, value = measure(o)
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
p.add_argument("what", choices=("play", "table", "space"))
p.add_argument("dir", nargs="?")
p.add_argument("--out")
p.add_argument("--match", default="build/match")
p.add_argument("--engine", default="build/simon-now.so")
p.add_argument("--openings")
p.add_argument("--levels", default="0:20")
p.add_argument("--pairs", type=int, default=200)
p.add_argument("--first", type=int, default=0)
p.add_argument("--nodes", type=int, default=90000)
p.add_argument("--jobs", type=int, default=1)
p.add_argument("--rows")
p.add_argument("--steps", type=int, default=21)
o = p.parse_args()
o.out = o.dir or o.out
{"play": play, "table": table, "space": space}[o.what](o)
