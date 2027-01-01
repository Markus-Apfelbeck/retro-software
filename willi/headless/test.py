#!/usr/bin/env python3
"""test: the programs of headless/build.py find the engine's moves: move, value and nodes of each board at a fixed depth, beside the C of the same tree.

  python3 headless/test.py --runner tools/m68k-run/.../m68k-run --dir build-headless [--only 000,020,040] [--depth 5] [--boards FILE] [--count N]

The C is compiled for this machine with each program's own flags (table, entries); the start of the network's first sum one off must be seen, or the
test fails. Without --boards: the 60 positions of tests/m68k/stop_fens.h. Our own code, MIT licence.
"""
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import build as headless  # noqa: E402
CPU = {"000": "68000", "020": "68020", "040": "68040"}


def host(out, machine, fault=False, hears=False):
    """The C behind the same front end (model.c) on this machine."""
    d = os.path.join(out, "host-" + machine + ("-fault" if fault else "-hears" if hears else ""))
    os.makedirs(d, exist_ok=True)
    headless.run.options.write(d)
    flags = [f for f in headless.MACHINES[machine][3] if f.startswith("-D") and f != "-DASM68K"]
    if headless.MACHINES[machine][4] == "68000":
        flags += ["-DWILLI_PROFILE=1", "-DWILLI_SMALL=1"]
    with open(os.path.join(WILLI, "c", "net_weights.h")) as f:
        text = f.read()
    if fault:
        text, n = re.subn(r"(#define NET_START 0x)([0-9a-f]{8})", lambda m: m[1] + "%08x" % (int(m[2], 16) + 0x01000000), text, count=1)
        if n != 1:
            raise SystemExit("test.py: the start of the network's first sum was not found")
    src = [os.path.join(WILLI, "c", n + ".c") for n in headless.run.CORE if n != "net"]
    with open(os.path.join(d, "net_weights.h"), "w") as f:
        f.write(text)
    with open(os.path.join(WILLI, "c", "net.c")) as f, open(os.path.join(d, "net.c"), "w") as g:
        g.write(f.read())
    exe = os.path.join(d, "willi")
    headless.sh(["cc", "-O2", "-w", "-fwrapv", "-DWILLI_READS_WHILE_THINKING", '-DUCI_NAME="%s"' % headless.engine_name(), "-I" + d, "-I" + os.path.join(WILLI, "c"),
                 "-I" + WILLI, "-I" + os.path.join(WILLI, "uci")] + flags + ["-DHEADLESS_HOST"] * hears +
                ["-o", exe, os.path.join(HERE, "model.c"), os.path.join(WILLI, "uci", "uci.c"), os.path.join(d, "net.c")] + src + ["-lm"])
    return exe


def answers(cmd, fens, depth, extra=""):
    text = "uci\n" + extra + "".join("ucinewgame\nposition fen %s\ngo depth %d\n" % (f, depth) for f in fens) + "quit\n"
    r = subprocess.run(cmd, input=text, capture_output=True, text=True)
    out, last = [], None
    for line in r.stdout.splitlines():
        if line.startswith("info depth"):
            w = line.split()
            last = (w[w.index("nodes") + 1], " ".join(w[w.index("score") + 1:w.index("score") + 3]))
        elif line.startswith("bestmove"):
            out.append((line,) + (last or ("", "")))
            last = None
    if r.returncode or len(out) != len(fens):
        raise SystemExit("test.py: %s: status %d, %d answers of %d\n%s" % (cmd[-1], r.returncode, len(out), len(fens), r.stderr[-500:]))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--runner", required=True)
    ap.add_argument("--dir", default=os.path.join(WILLI, "build-headless"))
    ap.add_argument("--only", default="000,020,040")
    ap.add_argument("--depth", type=int, default=5)
    ap.add_argument("--boards")
    ap.add_argument("--count", type=int, default=10000)
    ap.add_argument("--hash", type=int, default=0, help="megabytes, on both sides")
    a = ap.parse_args()
    path = a.boards or os.path.join(headless.run.HERE, "stop_fens.h")
    with open(path) as f:
        fens = [x.strip() for x in f if x.strip()] if a.boards else re.findall(r'"([^"]+ [wb] [^"]+)"', f.read())
    fens = fens[:a.count]
    extra = "setoption name Hash value %d\n" % a.hash if a.hash else ""
    bad = 0
    for m in a.only.split(","):
        want = answers([host(a.dir, m)], fens, a.depth, extra)
        fault = answers([host(a.dir, m, True)], fens, a.depth, extra)
        got = answers([a.runner, "--cpu", CPU[m], "--ram", str(max(16, 2 * a.hash + 8)), os.path.join(a.dir, "model-%s.elf" % m)], fens, a.depth, extra)
        off = sum(x != y for x, y in zip(want, got))
        seen = sum(x != y for x, y in zip(want, fault))
        nodes = sum(int(x[1] or 0) for x in got)
        print("headless %s: %d boards to depth %d, %d nodes: %d differ in move, value or nodes; a planted fault shows on %d"
              % (headless.MACHINES[m][0], len(fens), a.depth, nodes, off, seen), flush=True)
        bad += off or not seen
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
