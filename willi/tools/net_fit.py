#!/usr/bin/env python3
"""net_fit.py net_weights.h STEP.json > NEW.h: the output weights and the slopes of the curves as the fit by games found them.
STEP.json holds "tilt" (128 thousandths of the weights) and "slope" (128 thousandths of w * NET_Q), as the options O_ and L_ of the tuning build
take them; the arithmetic is the same to the last bit (C's division, towards zero). A file that already has slopes is refused: the fit's
numbers are meant for the weights that it began with."""
import json, re, sys
t = open(sys.argv[1]).read(); s = json.load(open(sys.argv[2]))
assert 'NET_SLOPES' not in t, 'this file has slopes already'
div = lambda a, b: abs(a) // b * (1 if a >= 0 else -1)
m = re.search(r'#define NET_OUT ((?:.*\\\n)*.*\n)', t); w = [int(x) for x in re.findall(r'-?\d+', m[1])]
q = int(re.search(r'#define NET_Q (\d+)', t)[1])
assert len(w) == len(s['tilt']) == 128 and len(s.get('slope', [0] * 128)) == 128
new = [a + div(a * b, 1000) for a, b in zip(w, s['tilt'])]
slope = [div(div(a * q, 100) * l, 10) for a, l in zip(w, s.get('slope', [0] * 128))]
def rows(v):
    return ', \\\n'.join('  { ' + ', '.join(map(str, v[i:i + 64])) + ' }' for i in (0, 64))
def lines(name, v):
    return f'#define {name} \\\n' + rows(v) + '\n'
out = t[:m.start()] + (lines('NET_OUT', new) if '{' in m[1] else '#define NET_OUT ' + ', '.join(map(str, new)) + '\n')
if any(slope):
    out += lines('NET_SLOPES', slope) if '{' in m[1] else '#define NET_SLOPES ' + ', '.join(map(str, slope)) + '\n'
sys.stdout.write(out + t[m.end():])
