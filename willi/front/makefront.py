#!/usr/bin/env python3
"""makefront: front_data.h, the tables of front.c, from openings.txt, gambits.txt and the long texts of text.h.

  python3 front/makefront.py        (in willi/; needs python-chess and a C compiler; the result is kept in the tree)

The keys come from the engine's own board (keytool.c), so front_data.h is made again if init_tables() ever draws other keys;
test_front.c fails until then. Our own code, MIT licence.
"""
import ast
import os
import re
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
        core = [os.path.join(WILLI, "c", f + ".c") for f in ("board", "movegen", "perft", "see", "eval", "eval_tuned", "net", "kpk_data", "tt", "search")]
        subprocess.run([os.environ.get("CC", "cc"), "-O1", "-w", "-DWILLI_PROFILE=1", "-DFRONT_KEYS_ONLY", "-I" + os.path.join(WILLI, "c"),
                        "-I" + HERE, "-o", tool, os.path.join(HERE, "keytool.c"), os.path.join(HERE, "front.c")] + core, check=True)
        text = "\n".join(" ".join(m.uci() for m in g) for g in games) + "\n"
        out = subprocess.run([tool], input=text, capture_output=True, text=True, check=True).stdout
    return [[int(k, 16) for k in line.split()] for line in out.strip().split("\n")]


def quoted(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


def lesson():
    text = open(os.path.join(HERE, "text.h")).read()
    return [ast.literal_eval(t) for t in re.findall(r'T\(LESSON_\d, ("[^\n]*")\)', text)]


def packed(texts):
    """The texts, each with a 0 behind it, and the pairs that the bytes from 128 on stand for: the commonest pair first."""
    s, pairs = [list(t.encode("ascii")) + [0] for t in texts], []
    while len(pairs) < 128:
        count = {}
        for t in s:
            last = None
            for p in zip(t, t[1:-1]):
                count[p] = count.get(p, 0) + (p != last)
                last = p if p != last else None
        best = max(sorted(count), key=count.get)
        if count[best] < 4:
            break
        code = 128 + len(pairs)
        pairs.append(best)
        for t in s:
            i = 0
            while i < len(t) - 1:
                if (t[i], t[i + 1]) == best:
                    t[i:i + 2] = [code]
                i += 1

    def plain(c):
        return bytes([c]) if c < 128 else plain(pairs[c - 128][0]) + plain(pairs[c - 128][1])

    def depth(c):
        return 0 if c < 128 else 1 + max(depth(pairs[c - 128][0]), depth(pairs[c - 128][1]))
    if [b"".join(map(plain, t[:-1])).decode() for t in s] != texts or max(depth(c) for t in s for c in t) > 15 or max(map(len, texts)) > 199:
        raise SystemExit("makefront: the long texts do not come back")
    return sum(s, []), pairs


def move16(m, weight=0):
    return m.from_square << 10 | m.to_square << 4 | weight


def table_of(values, each):
    return ["    " + ", ".join(values[i:i + each]) + "," for i in range(0, len(values), each)]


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
    longs, pairs = packed([t for g in gambits for t in g[1:5]] + lesson())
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
        table.append("    { %s, %d, %d, %d }," % (quoted(g[0]), black, len(moves), len(plies)))
        plies += [move16(m) for m in moves]
    o = ["/* front_data.h -- written by makefront.py from openings.txt and gambits.txt. Our own data, MIT licence. */",
         "#define OPENINGS %d" % len(names), "#define GAMBITS %d" % len(gambits), "#define NAMES_AT %d" % len(at),
         "#define MOVES_AT %d" % len(replies),
         "static const char *const opening_names[OPENINGS] = {"] + ["    %s," % quoted(n) for n in names] + ["};",
         "/* by key: an opening's number, or OPENINGS and a gambit's */", "static const u32 name_keys[NAMES_AT] = {"]
    o += table_of(["0x%08xu" % k for k in sorted(at)], 10) + ["};", "static const unsigned char names_at[NAMES_AT] = {"]
    o += table_of([str(at[k]) for k in sorted(at)], 24) + ["};",
         "/* the moves of the side that gives, by key; the weight counts the gambits that a move leads to */", "static const u32 move_keys[MOVES_AT] = {"]
    o += table_of(["0x%08xu" % k for (k, m), w in sorted(replies.items())], 10) + ["};", "static const unsigned short moves_at[MOVES_AT] = {"]
    o += table_of(["0x%04x" % (m | w) for (k, m), w in sorted(replies.items())], 16) + ["};", "static const unsigned char long_pairs[][2] = {"]
    o += table_of(["{ %d, %d }" % p for p in pairs], 12) + ["};", "/* the gambits' lines, what they give, what they get, their ideas; the lesson */", "static const unsigned char long_texts[] = {"]
    o += table_of([str(c) for c in longs], 32) + ["};", "const Gambit front_gambits[] = {"]
    o += table + ["};", "const unsigned short front_plies[] = {"]
    o += ["    " + ", ".join("0x%04x" % p for p in plies[i:i + 12]) + "," for i in range(0, len(plies), 12)] + ["};"]
    with open(os.path.join(HERE, "front_data.h"), "w") as f:
        f.write("\n".join(o) + "\n")
    print("makefront: %d names, %d gambits, %d positions, %d moves, %d bytes of long texts" % (len(names), len(gambits), len(at), len(replies), len(longs) + 2 * len(pairs)))


if __name__ == "__main__":
    main()
