#!/usr/bin/env python3
"""screen.py FRANZ OUTPUT: the game the program played on the emulated machine (cocoscreen, moves=yes), checked by the reference."""
import re
import subprocess
import sys

ENDS = {1: '1/2-1/2 stalemate', 2: '1-0 mate', 3: '0-1 mate', 4: '1/2-1/2 fifty moves', 5: '1/2-1/2 repetition', 6: '1/2-1/2 dead material'}
with open(sys.argv[2], encoding='utf-8') as f:
    text = f.read()
moves, said = re.search(r'^moves (.*)$', text, re.M)[1], int(re.search(r'^said (\d+)$', text, re.M)[1])
if ' 0 undefined instructions' not in text:
    sys.exit('screen: the processor met an undefined instruction')
end = subprocess.run([sys.argv[1], 'referee'], input=moves + '\n', capture_output=True, text=True).stdout.strip()
if said not in ENDS or end != ENDS[said]:
    sys.exit(f'screen: the program says {ENDS.get(said, "nothing")}, the referee {end}')
print(f'screen: a game of {len(moves.split())} half-moves, {end}, as the referee has it')
