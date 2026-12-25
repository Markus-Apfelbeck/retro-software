#!/usr/bin/env python3
"""p6prof.py PROGRAM COUNTS NODES [BEFORE-PROGRAM BEFORE-COUNTS]: tables from what tools/p6sim.c counted.

Per node and per function: instructions, micro-ops, clocks, wrong guesses, cache misses, stalls; and the same for the
groups of PLAN.md section 1a. With a second pair, the groups' figures before. Our own code, MIT licence.
"""
import bisect
import subprocess
import sys

GROUPS = [("exchanges", ("en_prise", "see_")),
          ("captures and moves", ("gen_captures", "generate", "gen_", "add_")),
          ("evaluation", ("eval", "pawn_fill", "material", "kpk")),
          ("checks and legality", ("gives_check", "legal_filter", "attacked", "check_info", "in_check", "is_legal", "legal_")),
          ("make and unmake", ("make", "unmake", "null", "undo")),
          ("search", ("qsearch", "search", "think", "static_threats", "max_en_prise")),
          ("move choice", ("pick", "qpick", "score_", "order", "next_")),
          ("table", ("tt_",))]
COLUMNS = ("instr", "uops", "clocks", "wrong", "I-miss", "D-miss", "stalls")


def group(name):
    for title, starts in GROUPS:
        if name.startswith(starts):
            return title
    return "other"


def read(program, counts):
    symbols = []
    for line in subprocess.run(["nm", "-n", program], capture_output=True, text=True, check=True).stdout.splitlines():
        field = line.split()
        if len(field) == 3 and field[1] in "tT" and not field[2].startswith(".L"):
            symbols.append((int(field[0], 16), field[2]))
    starts = [a for a, _ in symbols]
    functions, calls, clocks = {}, {}, 0
    with open(counts, encoding="ascii") as lines:
        clocks = int(lines.readline().split()[3])
        for line in lines:
            f = line.split()
            at = int(f[0], 16)
            i = bisect.bisect(starts, at) - 1
            name = symbols[i][1]
            if starts[i] == at:
                calls[name] = int(f[1])
            row = functions.setdefault(name, [0] * 7)
            for k, v in enumerate(f[1:]):
                row[k] += int(v)
    return functions, calls, clocks


def show(name, row, nodes, more=""):
    print("%-26s" % name + "".join("%9.*f" % (1 if k < 3 else 2, v / nodes) for k, v in enumerate(row)) + more)


def grouped(functions):
    out = {}
    for name, row in functions.items():
        have = out.setdefault(group(name), [0] * 7)
        for k, v in enumerate(row):
            have[k] += v
    return out


def main():
    functions, calls, clocks = read(sys.argv[1], sys.argv[2])
    nodes = float(sys.argv[3])
    print("%-26s" % "per node" + "".join("%9s" % c for c in COLUMNS) + "    calls  clocks/call")
    for name, row in sorted(functions.items(), key=lambda item: -item[1][2])[:40]:
        n = calls.get(name, 0)
        show(name, row, nodes, "%9.2f%9.0f" % (n / nodes, row[2] / n) if n else "")
    print()
    total = [sum(row[k] for row in functions.values()) for k in range(7)]
    before = grouped(read(sys.argv[4], sys.argv[5])[0]) if len(sys.argv) > 5 else {}
    for title, row in sorted(grouped(functions).items(), key=lambda item: -item[1][2]):
        show(title, row, nodes, "%8.1f %%" % (100 * row[2] / total[2]))
        if title in before:
            show("    before", before[title], nodes)
    show("all", total, nodes)
    if before:
        show("    before", [sum(row[k] for row in before.values()) for k in range(7)], nodes)
    print("clocks counted by the run, per node: %.1f" % (clocks / nodes))


if __name__ == "__main__":
    main()
