#!/usr/bin/env python3
"""makefront: front_data.h, the tables of front.c, from openings.txt and gambits.txt.

  python3 front/makefront.py        (in willi/; needs python-chess and a C compiler; the result is kept in the tree)

The keys come from the engine's own board (keytool.c), so front_data.h is made again if init_tables() ever draws other keys;
test_front.c fails until then. Our own code, MIT licence.
"""
import os
import subprocess
import tempfile

import chess

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(HERE)


def lines(name):
    for line in open(os.path.join(HERE, name)):
        if line.strip() and not line.startswith("#"):
            yield line.strip()


def moves_of(sans, name):
    b, out = chess.Board(), []
    for san in sans.split():
        try:
            out.append(b.push_san(san))
        except ValueError as e:
            raise SystemExit("makefront: %s: %s" % (name, e))
    return out


def keys(games):
    with tempfile.TemporaryDirectory() as d:
        tool = os.path.join(d, "keytool")
        core = [os.path.join(WILLI, "c", f + ".c") for f in ("board", "movegen", "perft", "see", "eval", "eval_tuned", "kpk_data", "tt", "search")]
        subprocess.run([os.environ.get("CC", "cc"), "-O1", "-w", "-DWILLI_PROFILE=1", "-DFRONT_KEYS_ONLY", "-I" + os.path.join(WILLI, "c"),
                        "-I" + HERE, "-o", tool, os.path.join(HERE, "keytool.c"), os.path.join(HERE, "front.c")] + core, check=True)
        text = "\n".join(" ".join(m.uci() for m in g) for g in games) + "\n"
        out = subprocess.run([tool], input=text, capture_output=True, text=True, check=True).stdout
    return [[int(k, 16) for k in line.split()] for line in out.strip().split("\n")]


def quoted(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


def move16(m, weight=0):
    return m.from_square << 10 | m.to_square << 4 | weight


def main():
    openings = [[f.strip() for f in l.split(": ", 1)] for l in lines("openings.txt")]
    gambits = [[f.strip() for f in l.split("|")] for l in lines("gambits.txt")]
    games = [moves_of(o[1], o[0]) for o in openings] + [moves_of(g[1], g[0]) for g in gambits]
    keyed = keys(games)
    names, at = [], {}
    for (name, _), k in zip(openings, keyed):
        if name not in names:
            names.append(name)
        if at.setdefault(k[-1], names.index(name)) != names.index(name):
            raise SystemExit("makefront: two names for one position: %s" % name)
    replies = {}
    plies, table = [], []
    for i, g in enumerate(gambits):
        moves, k = games[len(openings) + i], keyed[len(openings) + i]
        at[k[-1]] = len(names) + i                       # a gambit's name goes before an opening's
        black = len(moves) % 2 == 0
        for ply, m in enumerate(moves):
            if ply % 2 == black:
                key = (k[ply], move16(m))
                replies[key] = min(15, replies.get(key, 0) + 1)
        table.append("    { %s, %s, %s, %s,\n      %s, %d, %d, %d }," % (quoted(g[0]), quoted(g[1]), quoted(g[2]), quoted(g[3]), quoted(g[4]), black, len(moves), len(plies)))
        plies += [move16(m) for m in moves]
    o = ["/* front_data.h -- written by makefront.py from openings.txt and gambits.txt. Our own data, MIT licence. */",
         "#define OPENINGS %d" % len(names), "#define GAMBITS %d" % len(gambits), "#define NAMES_AT %d" % len(at),
         "#define MOVES_AT %d" % len(replies),
         "static const char *const opening_names[OPENINGS] = {"] + ["    %s," % quoted(n) for n in names] + ["};",
         "/* by key: an opening's number, or OPENINGS and a gambit's */", "static const NameAt names_at[NAMES_AT] = {"]
    o += ["    { 0x%08xu, %d }," % (k, at[k]) for k in sorted(at)] + ["};",
         "/* the moves of the side that gives, by key; the weight counts the gambits that a move leads to */", "static const MoveAt moves_at[MOVES_AT] = {"]
    o += ["    { 0x%08xu, 0x%04x }," % (k, m | w) for (k, m), w in sorted(replies.items())] + ["};", "const Gambit front_gambits[] = {"]
    o += table + ["};", "const unsigned short front_plies[] = {"]
    o += ["    " + ", ".join("0x%04x" % p for p in plies[i:i + 12]) + "," for i in range(0, len(plies), 12)] + ["};"]
    with open(os.path.join(HERE, "front_data.h"), "w") as f:
        f.write("\n".join(o) + "\n")
    print("makefront: %d names, %d gambits, %d positions, %d moves" % (len(names), len(gambits), len(at), len(replies)))


if __name__ == "__main__":
    main()
