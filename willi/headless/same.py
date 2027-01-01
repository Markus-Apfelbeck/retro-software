#!/usr/bin/env python3
"""same: the program without a screen plays as the disk's program: 60 positions (tests/m68k/stop_fens.h), each from an empty table to a fixed
depth, in both on the 68000 model of tools/m68k-run: the same move, value and number of nodes.

  python3 headless/same.py --runner M68K-RUN --disk build-amiga/willi-m68k.elf --dir build-headless [--depth 4]

The disk's program gets the positions at "willi play", as a player types them. Our own code, MIT licence.
"""
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import test  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--runner", required=True)
    ap.add_argument("--disk", required=True)
    ap.add_argument("--dir", required=True)
    ap.add_argument("--depth", type=int, default=4)
    a = ap.parse_args()
    with open(os.path.join(test.headless.run.HERE, "stop_fens.h")) as f:
        fens = re.findall(r'"([^"]+ [wb] [^"]+)"', f.read())[:60]
    text = "gambits never\nengine none\n" + "".join("fen %s\ngo\nengine none\n" % f for f in fens) + "quit\n"
    r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "2", a.disk, "play", "-d", str(a.depth), "-b", "off", "-c", "none"],
                       input=text, capture_output=True, text=True)
    want = re.findall(r"Willi plays (\S+)\s+\(depth \d+, score (-?\d+), (\d+) nodes", r.stdout)
    got = test.answers([a.runner, "--cpu", "68000", "--ram", "16", os.path.join(a.dir, "model-000.elf")], fens, a.depth)
    off = 0
    if len(want) != len(fens):
        raise SystemExit("same.py: the disk's program answered %d of %d positions\n%s" % (len(want), len(fens), r.stdout[-600:]))
    for f, w, (line, nodes, score) in zip(fens, want, got):
        kind, value = score.split()
        value = int(value) if kind == "cp" else (30000 - 2 * int(value) + 1 if int(value) > 0 else -30000 - 2 * int(value))
        if (w[0], int(w[1]), w[2]) != (line.split()[1], value, nodes):
            off += 1
            print("same.py: %s: disk %s, here %s %s %s" % (f, w, line, score, nodes))
    print("headless: %d positions to depth %d: %d differ from the disk's program in move, value or nodes" % (len(fens), a.depth, off))
    return 1 if off else 0


if __name__ == "__main__":
    sys.exit(main())
