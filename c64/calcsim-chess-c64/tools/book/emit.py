#!/usr/bin/env python3
"""book/emit: write the FBOOK2 assembler include (BOOKW, BOOKB) from two line files. A line: coordinate moves;
a move prefixed with '=' is path-only (matched, never offered). Lines are sorted and front-coded: k (plies
shared with the previous line), the further moves as (from, to) bytes in 0x88 (from | $08 if path-only), $FF;
$FE ends a book. usage: emit.py WHITE.lines BLACK.lines OUT.a [--note TEXT]"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import genhdr
def sq(u): return (ord(u[0]) - 97) | ((ord(u[1]) - 49) << 4)
def book(path):
    L = sorted({tuple(l.split()) for l in open(path) if l.strip() and not l.startswith('#')})
    L = [l for i, l in enumerate(L) if not (i + 1 < len(L) and L[i + 1][:len(l)] == l)]  # drop prefixes of later lines
    out, prev = [], ()
    for l in L:
        k = 0
        while k < min(len(l), len(prev)) and l[k] == prev[k]: k += 1
        assert k < 40 and len(l) <= 40, l
        out.append(k)
        for u in l[k:]:
            po = u.startswith('='); u = u.lstrip('=')
            out += [sq(u[0:2]) | (8 if po else 0), sq(u[2:4])]
        out.append(0xff); prev = l
    out.append(0xfe)
    return out, len(L)
w, nw = book(sys.argv[1]); b, nb = book(sys.argv[2])
note = sys.argv[sys.argv.index('--note') + 1] if '--note' in sys.argv else ''
with open(sys.argv[3], 'w') as f:
    f.write(f'; FBOOK2 books (tools/book/emit.py): White {nw} lines {len(w)} bytes, Black {nb} lines {len(b)} bytes. {note}\n')
    f.write(genhdr.BOOK_HEADER)              # the format comment (tools/genhdr.py)
    for name, data in (('BOOKW', w), ('BOOKB', b)):
        f.write(name + '\n')
        for i in range(0, len(data), 16): f.write('\t!byte ' + ','.join(f'${x:02x}' for x in data[i:i + 16]) + '\n')
print(f'White {nw} lines {len(w)} B, Black {nb} lines {len(b)} B')
