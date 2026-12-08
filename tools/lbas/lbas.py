#!/usr/bin/env python3
"""Labelled BASIC -> numbered IBM 5100 BASIC.

Source format:
  #SECTION 5000 5     next statements are numbered from 5000 in steps of 5
  LABEL: statement    defines LABEL for this statement
  ... @LABEL ...      a reference, replaced by the 4-digit line number
  ;; comment          dropped (also after a statement)
  %TEST statement     kept only with --build test (the test build); %PLAY only in the play build
The tool checks: sections do not overlap, every reference resolves, every line is at most 62 characters.
"""
import re, sys

def build(src, which='play'):
    lines, labels = [], {}
    n, step = None, 5
    for raw in src.splitlines():
        s = raw.split(';;')[0].rstrip()
        if not s.strip():
            continue
        if s.startswith('#SECTION'):
            _, base, st = s.split()
            base, st = int(base), int(st)
            if lines and base <= lines[-1][0]:
                raise SystemExit(f"section {base} overlaps line {lines[-1][0]}")
            n, step = base, st
            continue
        s = s.strip()
        if s.startswith('%TEST '):
            if which != 'test':
                continue
            s = s[6:]
        elif s.startswith('%PLAY '):
            if which != 'play':
                continue
            s = s[6:]
        m = re.match(r"([A-Z][A-Z0-9]*):\s*(.*)$", s)
        if m and not s.startswith('REM'):
            lab, s = m.groups()
            if lab in labels:
                raise SystemExit(f"label {lab} twice")
            labels[lab] = n
        if lines and n <= lines[-1][0]:
            raise SystemExit(f"line {n} overlaps {lines[-1][0]} at {s}")
        lines.append((n, s))
        n += step
    out = []
    for n, s in lines:
        def rep(m):
            if m.group(1) not in labels:
                raise SystemExit(f"unknown label {m.group(1)} in line {n}: {s}")
            return f"{labels[m.group(1)]:04d}"
        s = re.sub(r"@([A-Z][A-Z0-9]*)", rep, s)
        line = f"{n:04d} {s}"
        if len(line) > 62:
            raise SystemExit(f"line too long ({len(line)}): {line}")
        out.append(line)
    return "\n".join(out) + "\n", labels

if __name__ == '__main__':
    which = 'play'
    args = sys.argv[1:]
    if '--build' in args:
        i = args.index('--build')
        which = args[i + 1]
        del args[i:i + 2]
    text, labels = build(open(args[0]).read(), which)
    open(args[1], 'w').write(text)
    print(f"{args[1]}: {text.count(chr(10))} lines, {len(text)} characters ({which} build)")
