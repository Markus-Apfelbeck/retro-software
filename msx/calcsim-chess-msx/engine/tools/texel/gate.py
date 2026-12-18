#!/usr/bin/env python3
"""gate.py HARNESS BUILD.bin PST.asm FENS [--limit N]: the export gate of a tuned set.

Runs the harness's `eval` command (SETEND, then EVAL, on the emulated Z80, per position) on the engine build BUILD
(its .sym beside it) and compares every result with xeval.py's model of the set PST.asm (the file the build was
assembled from). FENS holds one position a line ("fen" or "fen|..."; the first field is taken). Exit 0 only when
every position agrees; the first differences are printed. The half-move clock of each FEN is kept, so the 50-move
term is part of the check."""
import argparse
import os
import subprocess
import sys
import tempfile

import chess

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import xeval  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("harness")
    ap.add_argument("build")
    ap.add_argument("pst")
    ap.add_argument("fens")
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()
    s = xeval.PstSet.read(a.pst)
    fens = []
    for line in open(a.fens):
        line = line.strip()
        if line and not line.startswith("#"):
            fens.append(line.split("|")[0].strip())
            if a.limit and len(fens) >= a.limit:
                break
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False,
                                     dir=os.environ.get("TMPDIR", os.path.expanduser("~/scratch/tmp"))) as f:
        f.write("\n".join(fens) + "\n")
        tmp = f.name
    env = dict(os.environ, MSXBIN=a.build, MSXSYM=a.build[:-4] + ".sym")
    out = subprocess.run([a.harness, "eval", tmp], env=env, capture_output=True, text=True, check=True).stdout.split()
    os.unlink(tmp)
    assert len(out) == len(fens), (len(out), len(fens))
    bad = 0
    for fen, z in zip(fens, out):
        m = xeval.evaluate(chess.Board(fen), s)
        if z == "ERR" or int(z) != m:
            bad += 1
            if bad <= 10:
                print(f"DIFF engine {z} model {m} | {fen}")
    print(f"gate: {len(fens)} positions, {bad} differences ({os.path.basename(a.build)} v model of {os.path.basename(a.pst)})")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
