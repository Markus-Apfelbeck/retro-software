#!/usr/bin/env python3
"""replay: after every search of whole games the A500 program's search and the C have the same nodes, move, score and tables (replay.c).

  python3 tests/m68k/replay.py --cc m68k-linux-gnu-gcc --runner PATH --out DIR [--where] PART...

PART: command files of integrity.py (integrity_games.py writes them). A game's searches are stopped at node counts, as the program's are,
and each begins with what the ones before have left, so that one entry too many in a table shows, even where the search that wrote it
came out the same. --where runs a third program, the search in C on the 68000's routines: where that one agrees with the C, the
difference comes from search.s, else from the quiescence or a routine below it. Our own code, MIT licence.
"""
import argparse
import concurrent.futures
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import run  # noqa: E402

OPTIONS = ["-DWILLI_FIXED_OPTIONS=.qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1", "-DWILLI_PAWN_ENTRIES=128"]


def build(a, name, variant, extra):
    core = run.CORE
    run.CORE = [n for n in core if n != "search"]                   # replay.c includes it
    try:
        return run.build(a.cc, a.out, "68000-a500", variant, mains=[os.path.join(run.HERE, "replay.c")], name=name,
                         extra=OPTIONS + ["-I" + run.HERE] + extra)
    finally:
        run.CORE = core


def lines(a, elf, part):
    with open(part) as f:
        try:
            r = subprocess.run([a.runner, "--cpu", "68000", "--ram", "8", elf], stdin=f, capture_output=True, text=True, errors="replace",
                               timeout=a.timeout)
        except subprocess.TimeoutExpired:
            raise SystemExit("replay.py: %s did not end in %d s on %s" % (elf, a.timeout, part))
    rows = r.stdout.splitlines()
    if not rows or rows[-1] != "E":
        raise SystemExit("replay.py: %s ended early on %s after %d lines: %s" % (elf, part, len(rows), (r.stderr.splitlines() or ["?"])[0]))
    return rows


def differences(x, y):
    """The names of what differs between two lines."""
    p, q = x.split()[2:], y.split()[2:]
    return [p[i] for i in range(0, min(len(p), len(q)), 2) if p[i + 1] != q[i + 1]]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--timeout", type=int, default=3600)
    ap.add_argument("--where", action="store_true")
    ap.add_argument("parts", nargs="+")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    elf = {"68k": build(a, "replay-68k", "asm", []), "C": build(a, "replay-c", "c", [])}
    if a.where:
        elf["C on the routines"] = build(a, "replay-csearch", "asm", ["-DREPLAY_C_SEARCH"])
    bad = searches = nodes = low = high = 0
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        jobs = {(p, k): pool.submit(lines, a, e, p) for p in a.parts for k, e in elf.items()}
        for p in a.parts:
            got = {k: jobs[p, k].result() for k in elf}
            mine = [x for x in got["68k"] if x[0] == "="]
            searches += len(mine)
            nodes += sum(int(x.split()[5]) for x in mine)
            low, high = min([low] + [int(x.split()[-3]) for x in mine]), max([high] + [int(x.split()[-1]) for x in mine])
            if [x for x in got["68k"] if x[0] == "?"]:
                bad += 1
                print("replay: a command that the test could not follow: " + [x for x in got["68k"] if x[0] == "?"][0])
            for k in elf:
                if k == "68k" or got[k] == got["68k"]:
                    continue
                wrong = [(x, y) for x, y in zip(got["68k"], got[k]) if x != y]
                bad += max(1, len(wrong))
                print("replay: %s: %d of %d searches differ from %s, the first: %s" % (os.path.basename(p), len(wrong), len(mine),
                      "the C alone" if k == "C" else "the search in C on the routines", ", ".join(differences(*wrong[0])) if wrong else "their number"))
                for x in wrong[0] if wrong else ():
                    print("    " + x)
    print("replay: %d parts, %d searches, %d nodes: %s" % (len(a.parts), searches, nodes, "every node, move, score and table as the C" if not bad else "%d DIFFER" % bad)
          + "; the history went from %d to %d" % (low, high))
    return 1 if bad or not searches else 0


if __name__ == "__main__":
    sys.exit(main())
