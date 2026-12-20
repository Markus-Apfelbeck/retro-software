#!/usr/bin/env python3
"""CHESS.APL -> the lines typed into IBM 5100 APL, in order, one a line, then the commands that save the workspace.

Lines starting with # are notes and are not typed. In the output, APL's underscored letters are written as the
Unicode circled capitals (A with a circle = A underscored: A, backspace, _), as in the source.

usage: typed.py CHESS.APL OUT.txt
"""
import sys

SAVE = ["INIT", ")ERASE INIT", "⎕LX←'CHESS'", ")MARK 20 1 4", ")SAVE 4 CHESSAPL"]

src, out = sys.argv[1], sys.argv[2]
lines = [l.rstrip('\n') for l in open(src, encoding='utf-8')]
typed = [l for l in lines if l.strip() and not l.startswith('#')] + SAVE
with open(out, 'w', encoding='utf-8') as f:
    f.write('\n'.join(typed) + '\n')
