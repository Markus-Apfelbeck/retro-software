#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
"""How fast does the level find the person?  A simulation, not games.

    adapt.py [ELO PER LEVEL] [SHARE OF DRAWS]

A person of fixed strength plays against levels at even distances. The rule is that of
simon_game_over: one level up after a win, one down after a defeat, the same after a draw; two
levels from the third equal result in a row on. The result follows the usual curve,
1 / (1 + 10^(-difference / 400)), and draws are taken evenly from both sides.
"""
import random, sys


def games(person, start, count, step, draws, lot):
    level, run, last = start, 0, 0
    for _ in range(count):
        yield level
        p = 1 / (1 + 10 ** ((level - person) * step / 400))
        d = draws * 4 * p * (1 - p)
        x = lot.random()
        result = 1 if x < p - d / 2 else 0 if x < p + d / 2 else -1
        run = run + 1 if result and result == last else 1
        last = result
        level = max(0, min(20, level + result * (2 if run > 2 else 1)))


def main():
    step = float(sys.argv[1]) if len(sys.argv) > 1 else 100
    draws = float(sys.argv[2]) if len(sys.argv) > 2 else 0.2
    lot = random.Random(1)
    marks = (0, 3, 5, 10, 20, 40)
    print(f"{step:.0f} Elo a level, start at level 8: mean distance from the person, in levels")
    print("person at" + "".join(f"{'game ' + str(m + 1):>10}" for m in marks))
    for person in (0, 2, 5, 8, 11, 14, 18):
        sums = [0.0] * (marks[-1] + 1)
        for _ in range(4000):
            for i, level in enumerate(games(person, 8, len(sums), step, draws, lot)):
                sums[i] += abs(level - person)
        print(f"{person:9}" + "".join(f"{sums[m] / 4000:10.1f}" for m in marks))


if __name__ == "__main__":
    main()
