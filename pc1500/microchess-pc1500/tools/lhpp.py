# lhpp.py SRC OUT: expands the two index macros of the MicroChess port for the LH5801 assembler (asm.ts).
#   %IX b  ->  U := D + b + XL (UH holds the data page's high byte throughout), A destroyed, C cleared
#   %IY b  ->  the same with YL
import re, sys
src, out = sys.argv[1:3]
lines = []
for l in open(src):
    m = re.match(r'^(\s*(?:[A-Za-z_][\w]*:)?\s*)%I([XY])\s+(\S+)(.*)$', l.rstrip('\n'))
    if m:
        lab, r, b, rest = m.groups()
        lines += [f"{lab}REC{rest}", f"        LDA {r}L", f"        ADI A,{b}", "        STA UL"]
    else:
        lines.append(l.rstrip('\n'))
open(out, 'w').write('\n'.join(lines) + '\n')
