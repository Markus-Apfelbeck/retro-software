#!/usr/bin/env python3
"""arms.py NAME=FILE [NAME=FILE ...] [--less A,B ...]: several new networks, each played against the standing one on the SAME openings, read together.

FILE: one game a line, "OPENING HALF-POINTS COLOUR": 0, 1 or 2 for the new network, and w or b, its colour. Each opening stands twice, once with each colour.
The two games of an opening are one observation, for they are alike. Elo with 95 % intervals. Refused are: openings missing in one file, played once, or twice
with the same colour.

  - A network goes on only if it leads by THREE standard errors. Several are looked at, and the best of several looks better than it is.
  - Of those the highest mean goes on, but the shorter of the SAME form is preferred if it leads too and lies within one standard error of their
    difference. NAME is FORM-LENGTH for this, as in new-8 and new-16; names without a hyphen are not compared so.
  - The twin may go on like any other. It is a finished network, whatever its rows were.
  - What goes on plays a final of its own, on openings that nobody has played. The figures here only choose; they are not a result.
  - --less A,B: the difference of two files, opening by opening. With the twin as B it tells what the new positions have added.

Test: python3 arms.py --test plants a gain, no gain, all games drawn, a missing opening, a game twice and a colour twice, and wants the right word each time.
SPDX-License-Identifier: MIT"""
import math
import random
import sys


def read(lines, name):
    pairs = {}
    for text in lines:
        if not text.strip():
            continue
        word = text.split()
        if len(word) != 3 or word[1] not in ('0', '1', '2') or word[2] not in ('w', 'b'):
            raise SystemExit(f'{name}: not "OPENING HALF-POINTS COLOUR": {text.strip()}')
        opening = word[0]
        if any(c == word[2] for _, c in pairs.setdefault(opening, [])):
            raise SystemExit(f'{name}: opening {opening} was played twice with the same colour')
        pairs[opening].append((int(word[1]), word[2]))
    for opening, games in pairs.items():
        if len(games) != 2:
            raise SystemExit(f'{name}: opening {opening} has {len(games)} game(s), not 2')
    if len(pairs) < 100:
        raise SystemExit(f'{name}: {len(pairs)} openings are too few for any word')
    return {k: sum(h for h, _ in v) / 4 for k, v in pairs.items()}


def mean(values):
    m = sum(values) / len(values)
    return m, math.sqrt(sum((v - m) ** 2 for v in values) / (len(values) - 1) / len(values))


def elo(m, s, at=0.5):
    """a share of points as Elo, by the slope at the score reached"""
    slope = 400 / math.log(10) / (at * (1 - at))
    return m * slope, s * slope


def judge(files, less, say=print):
    names = [n for n, _ in files]
    data = dict(files)
    if any(set(d) != set(data[names[0]]) for d in data.values()):
        raise SystemExit('the files have not played the same openings')
    for a, b in less:
        if a not in data or b not in data:
            raise SystemExit(f'--less {a},{b}: no such file was named')
    keys = sorted(data[names[0]])
    lead = {}

    def difference(a, b):
        return elo(*mean([data[a][k] - data[b][k] for k in keys]))

    for n in names:
        m, s = mean([data[n][k] for k in keys])
        e, se = elo(m - 0.5, s, m)
        say(f'{n}: {100 * m:.2f} % of {2 * len(keys)} games, {e:+.1f} Elo [{e - 1.96 * se:+.1f}, {e + 1.96 * se:+.1f}], {e / se if se else 0:+.1f} standard errors')
        if se and e >= 3 * se:
            lead[n] = e
    for a, b in less:
        e, se = difference(a, b)
        say(f'{a} less {b}, by opening: {e:+.1f} [{e - 1.96 * se:+.1f}, {e + 1.96 * se:+.1f}]')
    if not lead:
        say('none leads by three standard errors: the standing network stays')
        return None
    best = max(lead, key=lead.get)
    form, dash, length = best.rpartition('-')
    if dash and length.isdigit():
        for n in sorted((n for n in lead if n.rpartition('-')[0] == form and n.rpartition('-')[2].isdigit()), key=lambda n: int(n.rpartition('-')[2])):
            e, se = difference(best, n)
            if e <= se:
                best = n
                break
    say(f'goes on to a final on new openings: {best}')
    return best


def test():
    rnd = random.Random(1)

    def made(p, n=4000):
        return [f'{i} {sum(rnd.random() < p for _ in range(2))} {c}' for i in range(n) for c in 'wb']
    quiet = lambda *a: None
    good, level = read(made(.53), 'good'), read(made(.5), 'level')
    checks = [('a gain is found', judge([('new-8', good), ('new-16', level)], [], quiet) == 'new-8'),
              ('no gain, no word', judge([('new-8', level)], [], quiet) is None),
              ('the shorter one of two alike goes first', judge([('new-16', good), ('new-8', good)], [], quiet) == 'new-8'),
              ('all drawn, no word', judge([('new-8', read([f'{i} 1 {c}' for i in range(200) for c in 'wb'], 'drawn'))], [], quiet) is None)]
    for what, lines in (('a game missing', made(.5)[1:]), ('a game twice', made(.5) + ['5 2 w']), ('a colour twice', made(.5)[1:] + ['0 2 b']), ('an empty file', [])):
        try:
            read(lines, 'planted')
            checks.append((what + ' is refused', False))
        except SystemExit:
            checks.append((what + ' is refused', True))
    short = {k: v for k, v in good.items() if k != '7'}
    try:
        judge([('a', good), ('b', short)], [], quiet)
        checks.append(('other openings are refused', False))
    except SystemExit:
        checks.append(('other openings are refused', True))
    for what, ok in checks:
        print(('ok    ' if ok else 'WRONG ') + what)
    return 0 if all(ok for _, ok in checks) else 1


if __name__ == '__main__':
    args = sys.argv[1:]
    if args == ['--test']:
        sys.exit(test())
    less = []
    while '--less' in args:
        i = args.index('--less')
        less.append(tuple(args[i + 1].split(',')))
        del args[i:i + 2]
    if not args or any('=' not in a for a in args):
        sys.exit(__doc__)
    judge([(a.split('=', 1)[0], read(open(a.split('=', 1)[1]), a.split('=', 1)[0])) for a in args], less)
