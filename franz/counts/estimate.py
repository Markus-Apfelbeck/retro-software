#!/usr/bin/env python3
"""estimate.py: the clocks a node of the engine for the CoCo 3, estimated from counted fragments.

A calculation, not a measurement. It joins two things:
- how often each part of the search runs per node: measured on LEO VII.2, the project's 6502 engine, whose search this
  engine takes over (cycle profile of 19 December 2026: 150 game positions, 14.7 s of 6510 time each, 512,217 nodes,
  3,991 clocks a node, 85 % of the nodes in the quiescence search);
- what one run costs on the MC6809 and on the HD6309 in native mode: the fragments of engine.asm.
The rest of a node (window handling, the prunings, stage control) is not written yet; it is taken as LEO's clocks times
a factor with a range. The factor's middle comes from the parts that are written.

usage: estimate.py        prints the table of DESIGN.md, section 6
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'tools', 'asm6309'))
import asm6309  # noqa: E402

CLOCK = 28_636_360 / 16         # the NTSC CoCo 3 at double speed (service manual, 5.3)

# Part, LEO's clocks a node, [(runs a node, fragment without its "09 "/"63 ", or a fixed count for both)], what the
# fixed counts stand for.
PARTS = [
    ('make', 616.8, [(1.0465, 'make: board and lists'), (1.0465, 'make: record pointers'),
                     (0.55, 'make: key 32 bits'), (1.0465, 'make: scores mg and eg'),
                     (1.0465, 'make: clock, rights, phase'), (0.427, 'make: capture extra'), (1.0465, 22)],
     '22: tests for pawn, e.p., castling and promotion'),
    ('unmake', 219.7, [(1.0465, 'unmake (0.41 captures)'), (1.0465, 6)], '6: castling and promotion test'),
    ('generate captures', 805.0,
     [(5.6, 'gen: next slot, live piece'), (2.0, 8), (15.0, 'gen: ray step over an empty square'),
      (7.0, 'gen: ray end, no capture'), (0.486, 'attack: knight\'s 8 squares'),
      (0.477, 'attack: knight\'s 8 squares'), (2.9, 32), (1.333, 'gen: store a capture')],
     '8: a captured slot; 32: a pawn\'s two squares and its promotion test'),
    ('generate quiet moves', 353.6,
     [(0.84, 'gen: next slot, live piece'), (4.0, 'gen: ray step over an empty square'),
      (0.7, 'gen: ray end, no capture'), (1.92, 'gen: store a quiet move'), (0.84, 40)],
     '40: knight, king and pawn steps, castling'),
    ('check and attack tests', 316.1,
     [(0.9445, 'check test: no line, no knight'), (0.9445, 12), (0.536, 190), (1.0, 30)],
     '12: the walk where there is a line; 190: a full test over eight slots; 30: legality of a move'),
    ('evaluation', 184.9, [(1.041, 'eval: blend (k = 3 of 8)'), (1.041, 34), (1.0, 35)],
     '34: call, sign, half-move term; 35: passed pawns'),
    ('exchange evaluation', 358.2, [(6.71, 'see: slot that cannot reach'), (0.475, 40), (0.419, 25), (0.2072, 110)],
     '40: an attacker entered; 25: a list begun; 110: the exchange itself'),
    ('threat test', 107.0, [(3.78, 'see: slot that cannot reach'), (0.252, 60)], '60: set-up and value test'),
    ('table', 30.4, [(0.154, 'table: probe, miss'), (0.06, 'table: read a hit'), (0.0915, 'table: store an entry'),
                     (0.0915, 45)], '45: replacement, bound and age'),
    ('picking', 219.4, [(5.36, 'pick: one entry'), (1.774, 42)], '42: set-up, swap'),
    ('node and child', 156.4, [(1.0, 'node: count, window, score back'), (1.0, 'frame: call the child and come back')],
     ''),
]
REST = 3991 - sum(p[1] for p in PARTS)
REST_FACTORS = {'09': (0.65, 0.80, 0.95), '63': (0.50, 0.62, 0.75)}


def main():
    opcodes = asm6309.load_opcodes(os.path.join(HERE, '..', '..', 'tools', 'asm6309', 'opcodes.tsv'))
    asm = asm6309.Assembler(opcodes).assemble(os.path.join(HERE, 'engine.asm'))
    count = {f['name']: (f['emul'], f['native']) for f in asm.fragments}

    def cost(runs, form, native):
        return sum(n * (c if isinstance(c, (int, float)) else count[f'{form} {c}'][native]) for n, c in runs)

    print('| Part | LEO, 6510 (measured) | MC6809 | MC6809 code, native mode | HD6309 code, native mode |')
    print('|---|---:|---:|---:|---:|')
    totals = [0.0] * 4
    for name, leo, runs, _note in PARTS:
        row = [leo, cost(runs, '09', 0), cost(runs, '09', 1), cost(runs, '63', 1)]
        totals = [a + b for a, b in zip(totals, row)]
        print(f'| {name} | ' + ' | '.join(f'{v:.0f}' for v in row) + ' |')
    print('| written parts | ' + ' | '.join(f'{v:.0f}' for v in totals) + ' |')
    f09, f63 = REST_FACTORS['09'], REST_FACTORS['63']
    ratio = totals[2] / totals[1]
    rest = [[REST * f for f in f09], [REST * f * ratio for f in f09], [REST * f for f in f63]]
    print(f'| the rest, by factor | {REST:.0f} | ' + ' | '.join(f'{r[0]:.0f} to {r[2]:.0f}' for r in rest) + ' |')
    # The written parts are models of the straight path: their range is taken as -5 % to +20 %.
    low = [t * 0.95 + r[0] for t, r in zip(totals[1:], rest)]
    mid = [t * 1.07 + r[1] for t, r in zip(totals[1:], rest)]
    high = [t * 1.20 + r[2] for t, r in zip(totals[1:], rest)]
    print('| clocks a node | 3991 | ' + ' | '.join(f'{b:.0f} ({a:.0f} to {c:.0f})' for a, b, c in zip(low, mid, high)) + ' |')
    print('| nodes a second | 247 | ' + ' | '.join(f'{CLOCK / b:.0f} ({CLOCK / c:.0f} to {CLOCK / a:.0f})'
                                                    for a, b, c in zip(low, mid, high)) + ' |')


if __name__ == '__main__':
    main()
