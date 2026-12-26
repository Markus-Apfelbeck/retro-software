#!/usr/bin/env python3
"""options.py C-PROGRAM PROGRAM: the assembly must play as the C with every option, not only with the build's own.

The assembly of the picker and of the quiescence search stands for the C with certain options; with others the program has
to fall back to the C, and it leaves the search that was compiled for the build's own options (c/search.c). Each check
option of the UCI dialogue is turned over alone, then several together; the bench of both programs must be the same line
for line. An option that changes nothing is named, so that one that has stopped working shows. Our own code, MIT licence.
"""
import random
import re
import subprocess
import sys

DEPTH = "5"


def bench(program, settings):
    run = subprocess.run([program, "bench", DEPTH] + settings, capture_output=True, text=True, check=True)
    lines = run.stdout.splitlines()
    return [re.sub(r" cpu .*", "", line) for line in lines if not line.startswith("bench search")]


def main():
    text = subprocess.run([sys.argv[2], "uci"], input="uci\nquit\n", capture_output=True, text=True, check=False).stdout
    found = re.findall(r"^option name (\w+) type check default (true|false)", text, re.M)
    if len(found) < 20:
        sys.exit("options: only %d check options in the dialogue" % len(found))
    turned = [name + ("=false" if value == "true" else "=true") for name, value in found]
    random.seed(1)
    settings = [[]] + [[t] for t in turned] + [random.sample(turned, 4) for _ in range(20)]
    results, bad = [], 0
    for setting in settings:
        c, program = (bench(p, setting) for p in sys.argv[1:3])
        results.append(c)
        if c != program:
            bad += 1
            print("BAD %s: %s, the C %s" % (" ".join(setting) or "default", program[-1], c[-1]))
    idle = [s[0] for s, r in zip(settings[1:], results[1:]) if len(s) == 1 and r == results[0]]
    print("without effect at depth %s: %s" % (DEPTH, ", ".join(idle) or "none"))
    print("options: %d settings of %d options, %d different trees, %d differ from the C"
          % (len(settings), len(turned), len({tuple(r) for r in results}), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
