#!/usr/bin/env python3
"""net_order.py [-o OUT.h] NET_WEIGHTS.h: the same network with its units in the order that costs the 68000 the least.

Some units give nothing in nearly every middle game position. With four of them in the first long word of a view, and two pairs
of others that are often silent in the second, m68k/68000-late/net.s asks one long word and two words and saves their products.
The question is whether bit 7 of the units' bytes is clear, so their offsets move to 127 where the sums seen leave room for it
(no more sums than before within ROOM of an end), and to the nearest larger value otherwise: the test is right with any offset
from 127 on, and hits less. A silent unit gives 0 with slopes, too.
With 96 units (rows of 24 long words in, the form with NET_MORE for net.c out) the first two long words are four such units each and the
next two hold two pairs each.
NET_QUIET tells m68k/gen/net000.py that this has been done; it looks at the offsets itself. Run gen_asm68k.py afterwards.

The order of the units changes no value: a unit takes its weights, start, offset and slopes along, and the evaluation is a sum. Which
units are silent is counted here, in searches of the engine itself (C, on the host) with these weights, playing on from
positions of tools/book/book.lines. The last step after every other change of the weights, for it names the units anew; what
was unit k before, and the counts, go to stderr. Our own code, MIT licence."""
import argparse, functools, itertools, os, re, subprocess, sys, tempfile

WILLI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CORE = "board movegen perft see eval eval_tuned kpk_data tt search".split()
ROOM = 8                                    # what the bytes seen stay away from 0 and 255 after a shift
MAIN = r"""
#include <stdio.h>
#include <string.h>
#define NET_UNITS
#include "net.c"
#include "movegen.h"
#include "eval.h"
#include "search.h"
static unsigned long seen, at[NET_H][1024];
static signed char weight[768][NET_H];
static int middle;
/* Each evaluation: where every sum stands, in whole numbers, 0..255 its window; the bytes of every 23rd one of a middle game. */
void net_units(const Board *b, const u32 *t)
{
    int i, v, c, k;
    for (v = 0; v < 2; v++) {
        short sum[NET_H];
        for (i = 0; i < NET_H; i++)
            sum[i] = (short)(net_start[i >> 2] >> (24 - 8 * (i & 3)) & 255);
        for (c = 0; c < 2; c++)
            for (k = 0; k < b->pcount[c]; k++) {
                int s = b->plist[c][k];
                const signed char *w = weight[(row(SQUARES(b)[s], s, v) - net_in[0]) / (FIRST_H / 4)];
                for (i = 0; i < NET_H; i++)
                    sum[i] += w[i];
            }
        for (i = 0; i < NET_H; i++)
            at[i][sum[i] < -384 ? 0 : sum[i] > 639 ? 1023 : sum[i] + 384]++;
    }
    if (middle && seen % 23 == 0)
        for (i = 0; i < 2 * NET_H; i++)
            putchar((int)(t[LONG_OF(i / NET_H, i % NET_H >> 2)] >> (24 - 8 * (i & 3)) & 255));
    seen++;
}
int main(void)
{
    static char line[256];
    static Board b;
    SearchLimits lim;
    SearchResult res;
    int i, k;
    for (i = 0; i < 768; i++)
        for (k = NET_H - 1; k >= 0; k--) {          /* a negative weight has borrowed from the byte above it */
            static u32 w;
            if ((k & 3) == 3)
#if NET_H == 96
                w = k >= FIRST_H ? net_more[128 + i].row[(k - FIRST_H) >> 2] :
#else
                w =
#endif
                    net_in[i][k >> 2];
            weight[i][k] = (signed char)((int)((w & 255) ^ 128) - 128);
            w = (w - (u32)(long)weight[i][k]) >> 8;
        }
    init_tables();
    search_set_profile(WILLI_PROFILE_LIGHT);
    search_options.qs_tt = search_options.tt_eval = search_options.graded_threats = search_options.razoring = search_options.net_margins = 1;
    eval_second_fit = eval_net = eval_bare_pawns = 1;
    eval_init();
    search_init();
    memset(&lim, 0, sizeof lim);
    lim.quiet = 1;
    while (fgets(line, sizeof line, stdin)) {
        int kind = line[0];                 /* '-' 24 moves on, '+' 200, for the ranges in endings; '=' one long search */
        line[strcspn(line, ";\n")] = 0;
        if (set_fen(&b, line + 1) != 0) continue;
        search_clear();
        lim.max_nodes = kind == '=' ? 100000 : 1500;
        for (i = 0; i < (kind == '+' ? 200 : kind == '-' ? 24 : 1); i++) {
            middle = kind != '=' && i < 24 && b.phase >= 9 && b.count[QUEEN] && b.count[8 + QUEEN];
            think(&b, &lim, &res);
            if (!res.best) break;
            make_move(&b, res.best);
        }
    }
    for (i = 0; i < NET_H; i++, fprintf(stderr, "\n"))
        for (k = 0; k < 1024; k++) fprintf(stderr, "%lu ", at[i][k]);
    return 0;
}
"""


def in_two(rows):
    """The rows' text, rows as lists of long words in C: with 96 units the last 8 long words apart (c/net.h, NetMore)."""
    if len(rows[0]) != 24:
        return "#ifdef NET_ROWS\n" + "".join("{%s},\n" % ",".join(r) for r in rows) + "#endif\n"
    return in_two([r[:16] for r in rows]) + "#ifdef NET_MORE\n" + "".join("{{%s},{0}},\n" % ",".join(r[16:]) for r in rows) + "#endif\n"


def count(weights, positions):
    """The sampled bytes, view by view, and how often each unit's sum stood at -384..639, from searches with these weights."""
    with tempfile.TemporaryDirectory() as d:
        with open(os.path.join(d, "net_weights.h"), "w") as f:
            f.write(weights)
        with open(os.path.join(WILLI, "c", "net.c")) as f, open(os.path.join(d, "net.c"), "w") as g:
            g.write(f.read())               # beside the weights, so that it takes these
        with open(os.path.join(d, "main.c"), "w") as f:
            f.write(MAIN)
        exe = os.path.join(d, "count")
        subprocess.run([os.environ.get("CC", "cc"), "-O2", "-std=gnu89", "-w", "-I" + d, "-I" + os.path.join(WILLI, "c"), "-I" + WILLI, "-o", exe,
                        os.path.join(d, "main.c")] + [os.path.join(WILLI, "c", n + ".c") for n in CORE], check=True)
        r = subprocess.run([exe], input="".join(positions).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
    return r.stdout, [list(map(int, l.split())) for l in r.stderr.decode().splitlines()]


def main():
    p = argparse.ArgumentParser()
    p.add_argument("weights")
    p.add_argument("-o", "--out")
    p.add_argument("--positions", type=int, default=240)
    a = p.parse_args()
    with open(a.weights) as f:
        text = f.read()
    ints = lambda s: [int(x, 0) for x in re.findall(r"0x[0-9a-f]+|-?\d+", s)]
    define = lambda n: re.search(r"#define %s ((?:.*\\\n)*.*)" % n, text).group(1)
    H = int(define("NET_H"))
    if H not in (64, 96) or "NET_QUIET" in text:
        raise SystemExit("net_order.py: wants 64 or 96 units, not in an order of its own yet")
    longs = lambda s: [int(x, 16) for x in re.findall(r"0x([0-9a-f]{8})u", s)]
    offset, start = ints(define("NET_OFFSET")), longs(define("NET_START"))
    out = [ints(x) for x in re.findall(r"\{([^}]*)\}", define("NET_OUT"))]
    slopes = [ints(x) for x in re.findall(r"\{([^}]*)\}", define("NET_SLOPES"))] if "#define NET_SLOPES " in text else None
    known = set("NET_H NET_Q NET_OUT_BIAS NET_SQUARE NET_START NET_OUT NET_OFFSET NET_SLOPES NET_PARTS NET_KNOWS_PARTS".split())
    unknown = set(re.findall(r"^#define (\w+)", text, re.M)) - known
    if unknown:                             # what the tool does not carry over it must not lose
        raise SystemExit("net_order.py: unknown in the weights file: " + ", ".join(sorted(unknown)))
    rows = [longs(l) for l in text.split("#ifdef NET_ROWS")[1].splitlines() if l.startswith("{")]
    assert len(offset) == H and len(start) == H // 4 and [len(o) for o in out] == [H, H] and [len(x) for x in slopes or [offset, offset]] == [H, H] and len(rows) == 768 and all(len(r) == H // 4 for r in rows)

    def unpack(row):
        """The bytes as signed numbers; a negative one has borrowed from the byte above it."""
        v = []
        for w in row:
            four = []
            for _ in range(4):
                x = ((w & 255) ^ 128) - 128
                four.append(x)
                w = (w - x) >> 8
            v += four[::-1]
        return v

    def pack(v):
        return ["0x%08xu" % (sum(x << (24 - 8 * i) for i, x in enumerate(v[j:j + 4])) & 0xffffffff) for j in range(0, H, 4)]

    if H == 96:
        text = text.split("#ifdef NET_ROWS")[0] + in_two([["0x%08xu" % w for w in r] for r in rows])
    assert all(ints(" ".join(x[:-1] for x in pack(unpack(r)))) == r for r in rows)
    begin = [w >> s & 255 for w in start for s in (24, 16, 8, 0)]
    with open(os.path.join(WILLI, "tools", "book", "book.lines")) as f:
        book = f.read().splitlines()
    step = len(book) // a.positions
    sample = ["%s%s\n" % ("+" if i % 2 == 0 else "-", l.split(";")[0]) for i, l in enumerate(book[::step][:a.positions])]
    for name in ("uci/main.c", "tests/abtest.fen", "tests/m68k/stop_fens.h"):          # the ranges alone: positions of every kind
        with open(os.path.join(WILLI, name)) as f:
            sample += ["=%s\n" % x for x in re.findall(r"(?:[1-8a-zA-Z]+/){7}[1-8a-zA-Z]+ [wb] [-KQkq]+ [-a-h1-8]+(?: \d+ \d+)?", f.read())]
    data, ranges = count(text, sample)
    n = len(data) // H
    # The offsets that let a unit be asked are those from 127 on; the nearer to 127, the more often it is found silent. A sum outside
    # its byte moves its neighbour: an offset moves only if no more sums than before come within ROOM of the byte's ends or over them.
    def close(u, d):
        return sum(ranges[u][:384 + ROOM - d]) + sum(ranges[u][384 + 256 - ROOM - d:])
    to = []
    for u, o in enumerate(offset):
        to.append(next((t for t in range(127, max(o, 127) + 1) if close(u, t - o) <= close(u, 0) and 0 <= begin[u] + t - o <= 255), 0))
    fits = [t >= 127 for t in to]
    span = [(min(k for k in range(1024) if r[k]) - 384, max(k for k in range(1024) if r[k]) - 384) for r in ranges]
    silent = []
    for u in range(H):                      # one bit a view: bit 7 clear after the shift
        clear = bytes(49 if 0 <= k + to[u] - offset[u] <= 127 else 48 for k in range(256))
        silent.append(int(data[u::H].translate(clear), 2) if fits[u] else 0)
    share = lambda g: bin(functools.reduce(lambda x, y: x & y, (silent[u] for u in g))).count("1") / n
    order = sorted(range(H), key=lambda u: -share([u]))
    four = max(itertools.combinations(order[:12], 4), key=share)
    fours, pairs = [four], []
    if H == 96:
        fours.append(max(itertools.combinations([u for u in order if u not in four][:12], 4), key=share))
    rest = [u for u in order if not any(u in g for g in fours)][:24]
    one = sorted(itertools.combinations(rest, 2), key=lambda g: -share(g))
    while len(pairs) < (4 if H == 96 else 2):
        pairs.append(next(g for g in one if not any(set(g) & set(x) for x in pairs)))
    quiet = [u for g in fours + pairs for u in g]
    new = quiet + [u for u in range(H) if u not in quiet]
    use = next(k for k in ((16, 8, 4, 0) if H == 96 else (8, 4, 0)) if all(fits[u] for u in quiet[:k]))
    shift = [to[u] - offset[u] if u in quiet[:use] else 0 for u in range(H)]
    print("%d evaluations of the middle game; sums from all %d. units (offset, sums seen, new offset, silent):" % (n // 2, sum(ranges[0]) // 2), file=sys.stderr)
    print("  " + "; ".join("%d (%d, %d..%d, %d, %.1f %%)" % (u, offset[u], *span[u], offset[u] + shift[u], 100 * share([u])) for u in quiet), file=sys.stderr)
    print("all silent: the long words " + ", ".join("%.1f %%" % (100 * share(g)) for g in fours) + ", the words " + ", ".join("%.1f %%" % (100 * share(g)) for g in pairs)
          + " of the views; NET_QUIET %d" % use, file=sys.stderr)
    print("the old units in their new order: " + " ".join(map(str, new)), file=sys.stderr)
    head = text.split("#define NET_H ")[0].rstrip().replace("*/", "Its units in the order of tools/net_order.py. */")
    line = lambda n, v: "#define %s %s\n" % (n, v)
    if H == 96:
        head += "\n#ifndef NET_KNOWS_MORE\n#error \"the rows of 96 units stand in two parts (NET_ROWS, NET_MORE): an older net.c would lose the second\"\n#endif"
    t = head + "\n" + line("NET_H", H) + line("NET_Q", define("NET_Q")) + line("NET_PARTS", define("NET_PARTS")) + line("NET_OUT_BIAS", define("NET_OUT_BIAS")) + line("NET_SQUARE", define("NET_SQUARE"))
    t += line("NET_QUIET", "%d                  /* so many units, the first ones, are mostly silent: m68k/gen/net000.py */" % use)
    t += line("NET_START", ", ".join(pack([begin[u] + shift[u] for u in new])))
    for name, both in (("NET_OUT", out), ("NET_SLOPES", slopes)):
        if both:
            t += line(name, "{ %s }, \\\n    { %s }" % tuple(", ".join(str(o[u]) for u in new) for o in both))
    t += line("NET_OFFSET", ", ".join(str(offset[u] + shift[u]) for u in new))
    t += in_two([pack([v[u] for u in new]) for v in map(unpack, rows)])
    if a.out:
        with open(a.out, "w") as f:
            f.write(t)
    else:
        sys.stdout.write(t)


if __name__ == "__main__":
    main()
