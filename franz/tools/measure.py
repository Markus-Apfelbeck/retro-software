#!/usr/bin/env python3
"""measure.py RUN IMAGE GATE [EVERY] [--native]: the clocks a node by part, measured on the processor model.

RUN is the harness (harness/README.md), IMAGE build/m0, GATE a gate file. A part is a source file of asm/: each label's clocks
count for the file that defines it. Prints the table of DESIGN.md, section 6."""
import os
import re
import subprocess
import sys

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'asm')
PARTS = [('make and unmake', ['make']), ('generate captures', ['genc']), ('generate the other moves', ['genquiet', 'gen', 'evade']),
         ('check and legality', ['quick', 'attack']), ('evaluation', ['eval', 'blend']), ('exchange and threats', ['see']),
         ('table', ['table']), ('node, stages, picking', ['search', 'main']), ('root and start', ['think', 'init', 'perft'])]


def main():
    native = '--native' in sys.argv
    run, image, gate, *every = [a for a in sys.argv[1:] if a != '--native']
    home = {}
    for name in os.listdir(ASM):
        if name.endswith('.asm') and name != 'map.asm':
            with open(os.path.join(ASM, name), encoding='utf-8') as f:
                for line in f:
                    m = re.match(r'([A-Z]\w*)', line)
                    if m:
                        home.setdefault(m[1], name[:-4])
    for slot in range(33):              # the labels of the generators' copies, made by a macro
        home[f'CJ{slot}'], home[f'QJ{slot}'] = 'genc', 'genquiet'
    out = subprocess.run([run, image, *(['--native'] if native else []), '--profile', 'gate', gate, *every], capture_output=True, text=True, check=True).stdout
    head, *rows = out.splitlines()
    sums, unknown = {}, 0.0
    for row in rows:
        name, clocks = row.split()[:2]
        part = home.get(re.sub(r'^(W|B|QN|PO)_', '', name))
        if part is None:
            unknown += float(clocks)
        else:
            sums[part] = sums.get(part, 0) + float(clocks)
    print(head)
    total = 0
    for title, files in PARTS:
        v = sum(sums.get(f, 0) for f in files)
        total += v
        print(f'| {title} | {v:.0f} |')
    print(f'| all | {total + unknown:.0f} |' + (f'  (without a home: {unknown:.1f})' if unknown > 0.5 else ''))


if __name__ == '__main__':
    main()
