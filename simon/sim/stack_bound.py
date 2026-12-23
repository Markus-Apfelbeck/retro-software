#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
"""stack_bound.py OBJDUMP program.elf function... - the most stack a call can need.

Every Xtensa function of the windowed calling convention begins with
"entry a1, N": N bytes are its whole frame.  The deepest sum of frames along the
call graph is therefore an upper bound, and a sharper tool than painting the
stack: registers are written to memory only when the processor runs out of them,
so a painted stack can look unused where a frame lies.

Recursion and calls through pointers are reported; the engine has one of the
latter, the clock, whose stack is the firmware's.
"""
import re
import subprocess
import sys


def read(objdump, elf):
    frames, calls, pointers, name = {}, {}, {}, None
    text = subprocess.run([objdump, "-d", elf], check=True, capture_output=True, text=True).stdout
    for line in text.splitlines():
        if m := re.match(r"^[0-9a-f]+ <([^>]+)>:$", line):
            name = m[1]
            calls.setdefault(name, set())
        elif m := re.search(r"\tentry\ta1, (\d+)", line):
            frames[name] = int(m[1])
        elif m := re.search(r"\tcall(?:0|4|8|12)\t\S+ <([^>+]+)>", line):
            calls[name].add(m[1])
        elif re.search(r"\tcallx(?:4|8|12)\t", line):
            pointers[name] = pointers.get(name, 0) + 1
    return frames, calls, pointers


def deepest(function, frames, calls, path=()):
    if function in path:
        raise SystemExit("recursion: " + " > ".join(path + (function,)))
    best = max((deepest(c, frames, calls, path + (function,)) for c in calls.get(function, ())),
               default=(0, []))
    return best[0] + frames.get(function, 0), [function] + best[1]


def main():
    frames, calls, pointers = read(sys.argv[1], sys.argv[2])
    for function in sys.argv[3:]:
        size, path = deepest(function, frames, calls)
        through = sorted(f for f in set(path) if f in pointers)
        print(f"{size:5} bytes  {' > '.join(f'{p} {frames.get(p, 0)}' for p in path)}"
              + (f"  (calls through a pointer: {', '.join(through)})" if through else ""))


if __name__ == "__main__":
    main()
