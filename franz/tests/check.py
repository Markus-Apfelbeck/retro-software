#!/usr/bin/env python3
"""check.py PROGRAM: runs the reference engine's tests; exit status 0 if all pass."""
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SUITE = os.path.join(HERE, '..', '..', 'willi', 'tests', 'perftsuite.epd')      # the family's perft positions
POSITIONS = os.path.join(HERE, 'leo-vii2.txt')
VERIFY = ['r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1',
          '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1',
          'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1']


def main():
    program = os.path.abspath(sys.argv[1])
    failures = 0

    def run(what, *args):
        nonlocal failures
        done = subprocess.run([program, *args], capture_output=True, text=True)
        lines = done.stdout.strip().splitlines()
        if done.returncode:
            failures += 1
            print(f'FAILED {what}\n{done.stdout}{done.stderr}')
        else:
            print(f'{what}: {lines[-1]}')
        return lines[-1] if lines else ''

    run('rules', 'suite', SUITE, '5000000')
    for fen in VERIFY:
        run('make and unmake', 'verify', '3', fen)
    run('the search of LEO VII.2', 'gate', POSITIONS)
    run('the search of LEO VII.4', 'losers-last', 'two-banks', 'root-tables', 'gate', os.path.join(HERE, 'leo-vii4.txt'))
    with open(os.path.join(HERE, 'signatures.json'), encoding='utf-8') as f:
        for name, want in json.load(f)['bench'].items():
            line = run(name, *want['options'], 'bench', str(want['depth']), POSITIONS)
            m = re.fullmatch(r'bench depth \d+ nodes (\d+) signature ([0-9a-f]{8})', line)
            if not m or (int(m[1]), m[2]) != (want['nodes'], want['signature']):
                failures += 1
                print(f'FAILED {name}: expected {want["nodes"]} {want["signature"]}')
    return failures != 0


if __name__ == '__main__':
    sys.exit(main())
