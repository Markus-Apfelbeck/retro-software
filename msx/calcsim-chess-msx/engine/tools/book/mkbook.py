#!/usr/bin/env python3
"""mkbook.py - builds the MSX engine's opening book (engine/data/book.bin) with a strong engine as a black box.

Why. The book of 2026.1-2026.4 (CalcSim Chess C64's, 1,514 bytes) gives the engine one to three own moves in most
games; the loss analysis of the engine's online games found the first error after the book often made from a
position that was already worse. This tool builds a deeper book for the same file format and the same 4,096-byte
segment budget: the engine's own choices are replaced by a strong engine's where that is worth the bytes.

Inputs:
- a UCI engine used only as a black box (Stockfish 19: Threads 1, Hash 16, a fresh `ucinewgame` before every
  position, a fixed node budget, MultiPV 4), so every analysis depends on the position alone and is reproducible;
- the MSX engine itself in the project's cycle-exact harness (`chessmsxh xmove`: the engine's move after a move
  sequence from the start, at a fixed node budget on the emulated Z80), for its own move in each position;
- a reference set of opening lines (one line per row, "name<TAB>uci moves"), for which first moves are played and
  how often.

Model. Each colour has its own book (BOOKW for the engine as White, BOOKB as Black). A position in a book is reached
with a weight, the sum of two components:
- the game from the start (share ALPHA_REAL): the engine's own moves are the book's choices; the opponent's replies
  have the probabilities of the reply model below;
- a game whose first two moves of each side are set (share 1 - ALPHA_REAL; a test harness, a set-up start, a
  transposed move order): the first four plies with the reference set's frequencies, then as above. In those four
  plies the engine's moves are path-only (book.asm: matched, never offered) unless they are its own choice.
The reply model at an opponent's position mixes three sources: the reference set's continuation frequencies (where
at least MIN_REF lines pass), a softmax of the black box's MultiPV scores (temperature TAU, moves within REPLY_WINDOW
of the best), and the MSX engine's own move there (an engine opponent, and the engine against itself); replies below
P_MIN are not followed.

Choice. At the engine's position the book's move is one the black box scores within EPS of its best, and the
position after it must score at least FLOOR for the engine's side; no non-castling king move, and no non-capturing
queen move in the first eight own moves (the loss analysis's early queen and king moves); no repeated position.
Among the moves allowed the engine's own move is preferred (the position after the book is one its own search agrees
with), then the reference set's most played, then the black box's best. A position without an allowed move ends the
line there.

Selection. A position where the engine to move would itself play a move the black box scores lower than the book's
choice gains that difference ("regret", capped at REGRET_CAP) times its weight when it is in the book; every
position in the book also counts LAMBDA times its weight (the black box's estimate is noisy at this budget, and a
longer main line keeps the engine on known ground). Positions are added greedily by gain per byte (the bytes of the
path to them, and two more for a new line), within 4,096 bytes in all, at most OWN_MAX own moves deep.

Variant "deep" (DEEP_NODES > 0): the choice is the engine's own move at DEEP_NODES nodes, unless the black box scores
it more than DEEP_VETO below its best or below FLOOR (then the rule above); a position is worth DEEP_GAIN times its
weight when the booked move differs from the engine's 2,048-node move. Both variants were built and played against
the 2026.1 book at 10 s a move; neither scored better (README.md).

Usage:
    mkbook.py --uci ENGINE --xh CHESSMSXH --bin core.bin --sym core.sym --kpk DIR --ref LINES.txt
              --cache CACHE.jsonl --out book.bin --report REPORT.json [--jobs N]
"""
import argparse
import json
import math
import os
import subprocess
import sys
import tempfile
import threading
import time
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor

import chess

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fbk2  # noqa: E402

# the model's constants (recorded in the report)
CONST = dict(
    SF_NODES_OWN=1_000_000,   # the black box's nodes at the engine's positions (MultiPV 4)
    SF_NODES_OPP=500_000,     # and at the opponent's
    MULTIPV=4,
    XNODES=2048,              # the engine's own move: its node budget (about 10 s a move on the MSX2's Z80)
    ALPHA_REAL=0.5,
    MIN_REF=4,
    TAU=25.0,
    REPLY_WINDOW=80,
    BETA_REF=0.40, BETA_SF=0.35, BETA_X=0.25,
    P_MIN=0.05,
    W_MIN=0.0007,             # positions below this weight are not analysed
    EPS=10, FLOOR=-30,
    LAMBDA=10, REGRET_CAP=300,
    OWN_MAX=12,
    DEEP_NODES=0,             # variant "deep" (0 = off): the engine's own move at this node budget is the choice ...
    DEEP_VETO=50,             # ... unless the black box scores it more than this below its best
    DEEP_GAIN=100,            # the value of a position where the deep move differs from the 2,048-node move
    BUDGET=fbk2.MAXSIZE,
    SETPLY=4,                 # the plies a set start fixes
)
MATE = 10000


# ---------------------------------------------------------------------------------------------------------------
# the black box
class Uci:
    def __init__(self, path):
        self.p = subprocess.Popen([path], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        self.send("uci")
        self.wait("uciok")
        self.send("setoption name Threads value 1")
        self.send("setoption name Hash value 16")
        self.mpv = None

    def send(self, s):
        self.p.stdin.write(s + "\n")
        self.p.stdin.flush()

    def wait(self, tok):
        out = []
        while True:
            line = self.p.stdout.readline()
            if not line:
                raise RuntimeError("the UCI engine ended")
            line = line.strip()
            out.append(line)
            if line.startswith(tok):
                return out

    def go(self, fen, nodes, mpv, searchmoves=None):
        if mpv != self.mpv:
            self.send(f"setoption name MultiPV value {mpv}")
            self.mpv = mpv
        self.send("ucinewgame")
        self.send("isready")
        self.wait("readyok")
        self.send(f"position fen {fen}")
        self.send(f"go nodes {nodes}" + (f" searchmoves {' '.join(searchmoves)}" if searchmoves else ""))
        last, exact = {}, {}
        for line in self.wait("bestmove"):
            t = line.split()
            if not t or t[0] != "info" or "pv" not in t or "score" not in t:
                continue
            k = int(t[t.index("multipv") + 1]) if "multipv" in t else 1
            i = t.index("score")
            v = int(t[i + 2])
            if t[i + 1] == "mate":
                v = MATE - abs(v) if v > 0 else -MATE + abs(v)
            bound = t[i + 3] in ("upperbound", "lowerbound") if len(t) > i + 3 else False
            mv = t[t.index("pv") + 1]
            last[k] = (mv, v, bound)
            if not bound:
                exact[mv] = v
        res = []
        for k in sorted(last):
            mv, v, bound = last[k]
            res.append((mv, exact.get(mv, v)))
        res.sort(key=lambda x: -x[1])
        return res


class Pool:
    """The black box in N processes, with a cache of every answer (JSON lines, keyed by position and budget)."""

    def __init__(self, path, jobs, cache):
        self.path, self.jobs, self.cache_path = path, jobs, cache
        self.tl = threading.local()
        self.lock = threading.Lock()
        self.cache = {}
        if os.path.exists(cache):
            for line in open(cache):
                k, v = json.loads(line)
                self.cache[k] = v
        self.f = open(cache, "a")
        self.ex = ThreadPoolExecutor(max_workers=jobs)   # one engine process per worker thread, for the whole run

    def eng(self):
        if not hasattr(self.tl, "e"):
            self.tl.e = Uci(self.path)
        return self.tl.e

    def put(self, k, v):
        with self.lock:
            self.cache[k] = v
            self.f.write(json.dumps([k, v]) + "\n")
            self.f.flush()

    def multipv(self, fen, nodes):
        k = f"mpv|{fen}|{nodes}|{CONST['MULTIPV']}"
        if k not in self.cache:
            self.put(k, self.eng().go(fen, nodes, CONST["MULTIPV"]))
        return self.cache[k]

    def score(self, fen, nodes, mv):
        k = f"sm|{fen}|{nodes}|{mv}"
        if k not in self.cache:
            r = self.eng().go(fen, nodes, 1, [mv])
            self.put(k, r[0][1] if r else None)
        return self.cache[k]

    def run(self, tasks):
        return list(self.ex.map(lambda t: t[0](*t[1:]), tasks))


def fen0(b):
    """The position for the black box and the caches: the clocks set to 0 1 (a position, not a game)."""
    return b.epd() + " 0 1"


# ---------------------------------------------------------------------------------------------------------------
# the MSX engine's own move
class Xmove:
    def __init__(self, a, cache):
        self.a, self.cache = a, cache

    def batch(self, seqs, jobs, nodes=None):
        nodes = nodes or CONST["XNODES"]
        tag = "x|" if nodes == CONST["XNODES"] else f"x{nodes}|"    # (the first variant's keys stay as they were)
        todo = sorted({s for s in seqs if tag + " ".join(s) not in self.cache.cache})
        if todo:
            chunks = [todo[i::jobs] for i in range(jobs)]

            def one(ch):
                if not ch:
                    return []
                with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
                    for s in ch:
                        f.write((" ".join(s) or "-") + "\n")
                env = dict(os.environ, XAVERCPU="z80", XAVERSEGS="8", XAVERBNEW="0", XAVERKPK=self.a.kpk,
                           XAVERTMNEW=f"nodes:{nodes}")
                r = subprocess.run([self.a.xh, "xmove", self.a.bin, self.a.sym, f.name], capture_output=True,
                                   text=True, env=env, check=True)
                os.unlink(f.name)
                out = [x.split("\t")[0].split()[0] for x in r.stdout.splitlines()]
                assert len(out) == len(ch)
                return list(zip(ch, out))

            with ThreadPoolExecutor(max_workers=jobs) as ex:
                for res in ex.map(one, chunks):
                    for s, m in res:
                        self.cache.put(tag + " ".join(s), m)
        return {s: self.cache.cache[tag + " ".join(s)] for s in seqs}


# ---------------------------------------------------------------------------------------------------------------
def board_of(seq):
    b = chess.Board()
    for u in seq:
        b.push_uci(u)
    return b


def allowed(b, mv, ownno):
    m = chess.Move.from_uci(mv)
    p = b.piece_at(m.from_square)
    if p.piece_type == chess.KING and not b.is_castling(m):
        return False
    if p.piece_type == chess.QUEEN and ownno <= 8 and not b.is_capture(m):
        return False
    return True


class Node:
    __slots__ = ("seq", "wr", "wf", "kids", "choice", "regret", "xm", "dec", "why", "sfbest")

    def __init__(self, seq):
        self.seq, self.wr, self.wf, self.kids = seq, 0.0, 0.0, {}
        self.choice, self.regret, self.xm, self.dec, self.why, self.sfbest = None, 0.0, None, False, "", None


def build_tree(colour, ref, pool, xm, jobs, log):
    """Phase A: the candidate tree of one colour's book, level by level (analyses in parallel per level)."""
    C = CONST
    root = Node(())
    root.wr, root.wf = C["ALPHA_REAL"], 1.0 - C["ALPHA_REAL"]
    nodes = {(): root}
    level = [root]
    ply = 0
    while level:
        own_side = (ply % 2 == 0) == (colour == chess.WHITE)
        ownno = ply // 2 + 1                      # the engine's own move number at an own position
        if (own_side and ownno > C["OWN_MAX"]) or (not own_side and (ply + 1) // 2 + 1 > C["OWN_MAX"]):
            break                                  # past the engine's last book move
        live = [n for n in level if n.wr + n.wf >= C["W_MIN"]]
        # analysed: every position of a game from the start, and every one from the set plies on (before them a set
        # start's moves come from the reference set alone)
        need = [n for n in live if n.wr > 0 or ply >= C["SETPLY"]]
        needs = {n.seq for n in need}
        t0 = time.time()
        fens = {n.seq: fen0(board_of(n.seq)) for n in need}
        nodes_sf = C["SF_NODES_OWN"] if own_side else C["SF_NODES_OPP"]
        pool.run([(pool.multipv, f, nodes_sf) for f in sorted(set(fens.values()))])
        xmv = xm.batch([n.seq for n in need], jobs)
        deep = xm.batch([n.seq for n in need], jobs, C["DEEP_NODES"]) if own_side and C["DEEP_NODES"] else {}
        if own_side:   # the engine's own moves scored, when the MultiPV lines do not hold them
            extra = set()
            for n in need:
                mp = dict(map(tuple, pool.multipv(fens[n.seq], nodes_sf)))
                for m in (xmv[n.seq], deep.get(n.seq)):
                    if m and m not in mp:
                        extra.add((pool.score, fens[n.seq], nodes_sf, m))
            pool.run(sorted(extra, key=lambda t: t[1:]))
        nxt = {}

        def child(n, mv):
            s = n.seq + (mv,)
            if s not in nxt:
                nxt[s] = nodes.setdefault(s, Node(s))
            n.kids[mv] = nxt[s]
            return nxt[s]

        for n in live:
            b = board_of(n.seq)
            refn = ref.get(n.seq, 0)
            refk = {m: ref.get(n.seq + (m,), 0) for m in ref_next(ref, n.seq)}
            if own_side:
                if n.seq in needs:
                    f = fens[n.seq]
                    mp = [tuple(x) for x in pool.multipv(f, C["SF_NODES_OWN"])]
                    d = dict(mp)
                    x = xmv[n.seq]
                    n.xm = x
                    sx = d[x] if x in d else pool.score(f, C["SF_NODES_OWN"], x)
                    best = mp[0][1]
                    n.sfbest = mp[0][0]
                    seen = {board_of(n.seq[:i]).epd() for i in range(len(n.seq) + 1)}
                    cands = []
                    for mv, v in mp:
                        if v < best - C["EPS"] or v < C["FLOOR"] or not allowed(b, mv, ownno):
                            continue
                        b.push_uci(mv)
                        rep = b.epd() in seen
                        b.pop()
                        if not rep:
                            cands.append((mv, v))
                    dm = deep.get(n.seq)
                    sd = None if dm is None else (d[dm] if dm in d else pool.score(f, C["SF_NODES_OWN"], dm))
                    b2 = b.copy()
                    if dm is not None:
                        b2.push_uci(dm)
                    if (dm is not None and sd is not None and sd >= best - C["DEEP_VETO"] and sd >= C["FLOOR"]
                            and allowed(b, dm, ownno) and b2.epd() not in seen):
                        # variant "deep": the engine's own long search, the black box only as a veto
                        n.choice, n.why, n.dec = dm, "deep", True
                        n.regret = C["DEEP_GAIN"] if dm != x else 0
                    elif cands:
                        cm = [m for m, _ in cands]
                        if x in cm:
                            pick, n.why = x, "own"
                        elif any(refk.get(m, 0) for m in cm):
                            pick, n.why = max(cm, key=lambda m: (refk.get(m, 0), -cm.index(m))), "ref"
                        else:
                            pick, n.why = cm[0], "best"
                        n.choice = pick
                        n.regret = min(C["REGRET_CAP"], max(0, dict(cands)[pick] - (sx if sx is not None else best)))
                        if C["DEEP_NODES"]:          # the deep variant values a changed move alike, whoever chose it
                            n.regret = C["DEEP_GAIN"] if pick != x else 0
                        n.dec = True
                    else:
                        n.why = "none: " + ("below the floor" if best < C["FLOOR"] else "no allowed move")
                if ply < C["SETPLY"]:
                    for mv, k in refk.items():
                        if k and refn:
                            child(n, mv).wf += n.wf * k / refn
                    if n.choice and n.wr > 0:
                        child(n, n.choice).wr += n.wr
                elif n.choice:
                    c = child(n, n.choice)
                    c.wr += n.wr
                    c.wf += n.wf
            elif n.seq not in needs:
                for mv, k in refk.items():
                    if k and refn:
                        child(n, mv).wf += n.wf * k / refn
            else:
                f = fens[n.seq]
                mp = [tuple(x) for x in pool.multipv(f, C["SF_NODES_OPP"])]
                best = mp[0][1]
                q = defaultdict(float)
                bs = C["BETA_SF"]
                br = C["BETA_REF"] if refn >= C["MIN_REF"] else 0.0
                bx = C["BETA_X"]
                z = sum(math.exp((v - best) / C["TAU"]) for m, v in mp if v >= best - C["REPLY_WINDOW"])
                for m, v in mp:
                    if v >= best - C["REPLY_WINDOW"]:
                        q[m] += bs * math.exp((v - best) / C["TAU"]) / z
                if br:
                    for m, k in refk.items():
                        q[m] += br * k / refn
                q[xmv[n.seq]] += bx
                tot = bs + br + bx
                reply = {m: p / tot for m, p in q.items() if p / tot >= C["P_MIN"]}
                if ply < C["SETPLY"]:
                    for mv, k in refk.items():
                        if k and refn:
                            child(n, mv).wf += n.wf * k / refn
                    for mv, p in reply.items():
                        child(n, mv).wr += n.wr * p
                else:
                    for mv, p in reply.items():
                        c = child(n, mv)
                        c.wr += n.wr * p
                        c.wf += n.wf * p
        log(f"{'W' if colour else 'B'} ply {ply:2d}: {len(level)} positions, {len(live)} above W_MIN, "
            f"{len(need)} analysed, {time.time() - t0:.0f} s")
        level = list(nxt.values())
        ply += 1
    return nodes


def ref_next(ref, seq):
    return ref.get(("next",) + seq, ())


def load_ref(path):
    cnt = Counter()
    nxt = defaultdict(set)
    for line in open(path):
        if not line.strip() or line.startswith("#"):
            continue
        mv = line.rstrip("\n").split("\t")[1].split()
        for i in range(len(mv) + 1):
            cnt[tuple(mv[:i])] += 1
            if i < len(mv):
                nxt[tuple(mv[:i])].add(mv[i])
    ref = dict(cnt)
    for k, v in nxt.items():
        ref[("next",) + k] = tuple(sorted(v))
    return ref


# ---------------------------------------------------------------------------------------------------------------
def value(n, ply_set):
    """A booked position's gain: its weight (the set-start share only once the engine thinks) times regret + LAMBDA."""
    w = n.wr + (n.wf if len(n.seq) >= ply_set else 0.0)
    return w * (n.regret + CONST["LAMBDA"])


def select(trees, log):
    """Phase B: greedy by gain per byte over both books, within the budget."""
    C = CONST
    sel = {c: {()} for c in trees}
    budget = C["BUDGET"] - 8 - 2      # the header and the two books' end bytes
    used = 0
    it = 0
    while True:
        best = None
        for c, nodes in trees.items():
            S = sel[c]
            root = nodes[()]
            # DFS: (node, new edges to it, gain on the way, the attachment's leaf state)
            stack = [(root, 0, 0.0, None)]
            while stack:
                n, ne, g, att = stack.pop()
                insel = n.seq in S
                if insel:
                    att = n
                if n.dec and n.choice in n.kids and n.kids[n.choice].seq not in S:
                    a = att
                    # the new path hangs below its attachment, the deepest selected position on the way: when
                    # that is a line's end, the line grows; otherwise a new line costs its k and FFh bytes
                    leaf = a is not None and a.seq != () and not any(k.seq in S for k in a.kids.values())
                    cost = 2 * (ne + 1) + (0 if leaf else 2)
                    gain = g + value(n, C["SETPLY"])
                    if used + cost <= budget and gain > 0:
                        r = gain / cost
                        if best is None or r > best[0]:
                            best = (r, c, n.kids[n.choice].seq, cost, gain)
                for mv, k in n.kids.items():
                    if k.seq in S:
                        stack.append((k, 0, 0.0, None))
                    else:
                        g2 = g + (value(n, C["SETPLY"]) if n.dec and mv == n.choice else 0.0)
                        stack.append((k, ne + 1, g2, att))
        if best is None:
            break
        _, c, seq, cost, gain = best
        for i in range(len(seq) + 1):
            sel[c].add(seq[:i])
        used += cost
        it += 1
    log(f"selection: {it} additions, {used + 10} bytes by the cost model")
    return sel


def to_lines(colour, nodes, S):
    """The selected positions as book lines; an own move that is not its position's choice is path-only."""
    out = []
    for s in sorted(S):
        if s == () or any(k.seq in S for k in nodes[s].kids.values()):
            continue
        line = []
        for i, mv in enumerate(s):
            par = nodes[s[:i]]
            own = (i % 2 == 0) == (colour == chess.WHITE)
            line.append((mv, own and not (par.dec and par.choice == mv)))
        assert not line[-1][1], "a line must end with an offered move"
        out.append(line)
    return out


def main():
    ap = argparse.ArgumentParser()
    for k in ("uci", "xh", "bin", "sym", "kpk", "ref", "cache", "out", "report"):
        ap.add_argument("--" + k, required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--set", action="append", default=[], help="KEY=VALUE: a constant changed (for trials)")
    a = ap.parse_args()
    for kv in a.set:
        k, v = kv.split("=")
        assert k in CONST, k
        CONST[k] = type(CONST[k])(float(v)) if isinstance(CONST[k], int) else float(v)
    t0 = time.time()

    def log(s):
        print(f"[{time.time() - t0:7.0f} s] {s}", flush=True)

    pool = Pool(a.uci, a.jobs, a.cache)
    xm = Xmove(a, pool)
    ref = load_ref(a.ref)
    trees = {}
    for colour in (chess.WHITE, chess.BLACK):
        trees[colour] = build_tree(colour, ref, pool, xm, a.jobs, log)
    sel = select(trees, log)
    books = {"W": to_lines(chess.WHITE, trees[chess.WHITE], sel[chess.WHITE]),
             "B": to_lines(chess.BLACK, trees[chess.BLACK], sel[chess.BLACK])}
    data = fbk2.write(books)
    open(a.out, "wb").write(data)
    rep = {"const": CONST, "bytes": len(data), "lines": {k: len(v) for k, v in books.items()}, "positions": {}}
    for colour, k in ((chess.WHITE, "W"), (chess.BLACK, "B")):
        S = sel[colour]
        dec = [trees[colour][s] for s in S if s != () and trees[colour][s].dec and
               trees[colour][s].kids.get(trees[colour][s].choice) is not None and
               trees[colour][s].kids[trees[colour][s].choice].seq in S]
        rep["positions"][k] = [{"seq": " ".join(n.seq), "choice": n.choice, "own": n.xm, "sfbest": n.sfbest,
                                "why": n.why, "regret": n.regret, "wr": round(n.wr, 6), "wf": round(n.wf, 6)}
                               for n in sorted(dec, key=lambda n: n.seq)]
        rep["lines"][k + "_maxown"] = max((sum(1 for i, _ in enumerate(l) if (i % 2 == 0) == (colour == chess.WHITE))
                                           for l in books[k]), default=0)
        an = [n for n in trees[colour].values() if n.xm is not None and (len(n.seq) % 2 == 0) == (colour == chess.WHITE)]
        rep["analysed_own"] = rep.get("analysed_own", {})
        rep["analysed_own"][k] = dict(Counter(n.why.split(":")[0] if n.why else "-" for n in an))
    json.dump(rep, open(a.report, "w"), indent=1)
    log(f"book: {len(data)} bytes, {rep['lines']}")


if __name__ == "__main__":
    main()
