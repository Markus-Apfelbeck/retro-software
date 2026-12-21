#!/usr/bin/env python3
"""score.py FRANZ GAMES.jsonl: the match result from Franz's side, with a 95 % interval over pairs.

FRANZ is the reference engine; it computes every game's end again from the moves. Prints score, games, wins, draws, losses, the
five kinds of pairs, the Elo difference with its interval, and what each side spent."""
import json
import math
import subprocess
import sys


def elo(p):
    p = min(max(p, 1e-6), 1 - 1e-6)
    return -400 * math.log10(1 / p - 1)


def main():
    games = [json.loads(x) for x in open(sys.argv[2], encoding='utf-8')]
    referee = subprocess.run([sys.argv[1], 'referee'], input=''.join(g['moves'] + '\n' for g in games), capture_output=True, text=True, check=True)
    for g, line in zip(games, referee.stdout.splitlines(), strict=True):
        if line.split('\t')[0] != f'{g["result"]} {g["end"]}':
            raise SystemExit(f'line {g["line"]}, Franz {g["franz"]}: played as {g["result"]} {g["end"]}, the referee says {line}')
    points, pairs = {'1-0': 1.0, '0-1': 0.0, '1/2-1/2': 0.5}, {}
    for g in games:
        p = points[g['result']]
        pairs.setdefault(g['line'], {})[g['franz']] = p if g['franz'] == 'white' else 1 - p
    whole = [sum(v.values()) for v in pairs.values() if len(v) == 2]
    n = len(whole)
    if n < 2 or 2 * n != len(games):
        raise SystemExit(f'{len(games)} games, {n} whole pairs')
    kinds = [whole.count(k / 2) for k in range(5)]
    single = [x for v in pairs.values() for x in v.values()]
    mean = sum(whole) / n / 2
    error = 1.959964 * math.sqrt(sum((x / 2 - mean) ** 2 for x in whole) / (n - 1) / n)
    print(f'{sum(whole):g} of {2 * n} ({100 * mean:.1f} %), +{single.count(1.0)} ={single.count(0.5)} -{single.count(0.0)}, pairs {kinds}')
    print(f'Elo {elo(mean):+.1f} [{elo(mean - error):+.1f}, {elo(mean + error):+.1f}]')
    ends = {}
    for g in games:
        ends[g['end']] = ends.get(g['end'], 0) + 1
    print('ends:', ', '.join(f'{k} {v}' for k, v in sorted(ends.items(), key=lambda x: -x[1])))
    for name, white in (('Franz', 'white'), ('the other', 'black')):
        rows = []
        for g in games:
            plies = len(g['moves'].split())
            first = plies - len(g['searched'])
            rows += [s for i, s in enumerate(g['searched'], first) if (i % 2 == 0) == (g['franz'] == white)]
        print(f'{name}: {len(rows)} moves, {sum(r[3] for r in rows) / len(rows):.0f} clocks, {sum(r[2] for r in rows) / len(rows):.0f} nodes, depth '
              f'{sum(r[1] for r in rows) / len(rows):.2f} a move, longest {max(r[3] for r in rows)} clocks')


if __name__ == '__main__':
    main()
