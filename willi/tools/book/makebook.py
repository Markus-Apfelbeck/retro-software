#!/usr/bin/env python3
"""makebook: the opening book of CalcSim Chess Amiga 500, grown and checked with Stockfish 19.

  python3 makebook.py gather --scores FILE --stockfish PATH [--jobs 2] [--entries N] [--until HH:MM]
  python3 makebook.py check  --scores FILE --checks FILE --stockfish PATH [--jobs 2] [--entries N] [--until HH:MM]
  python3 makebook.py build  --scores FILE [--checks FILE] [--entries N] --out FILE

Where the book comes from. Stockfish 19 is run as a program, over UCI alone; no code, network or table of it is in the
book, only moves and scores it gave. theory.txt and gambits.txt name the replies of general opening theory that the
book has to be ready for. No opening book and no games of another program are used.

The tree. It grows from the initial position, once for each colour the program can have. Every position is searched by
Stockfish 19 to depth DEPTH with the MULTIPV best moves, one thread, 32 MB of table, cleared before every search, so
that a score does not depend on what was searched before.
  * Where the program is to move, the book takes the moves within a margin of the best, the more of them the earlier in
    the game (own_rule), each valued by the search of the position it leads to and drawn in play by a weight that
    falls with its loss. A move below FLOOR for the program is taken only if the position holds nothing better by
    more than NEAR (after 1.e4 e5 2.Nf3 Black's best is -39 already), and none below SINK, nor one after which a
    reply of the opponent in the tree leaves the program nothing above REFUTED.
  * Where the opponent is to move, the replies are Stockfish's best ones, the replies of general theory and the gambits,
    mixed by SHARE. The product of the shares along the way is the chance to come to a position; the positions
    are searched in the order of that chance, and the book ends where it falls below a limit, which is chosen so that
    the book holds --entries moves. A position after a gambit counts as at least GAMBIT.
A position reached by two orders of moves is one position, with the chances of both.

gather searches what the tree asks for and appends each result to --scores (one JSON line each), until the book has
--entries moves or the time is up; it can be stopped and started. check searches the position after every move of the
book once more, alone and deeper (CHECK_DEPTH). build writes the book as "FEN;move;weight" lines for booktool pack; with
--checks the deeper value of a move takes the place of the first one, and the rules are applied to it. build also
takes out the moves by which a game inside the book could come round to a position it had (circles).
build needs no Stockfish.

Our own code, MIT licence.
"""
import argparse
import collections
import datetime
import gzip
import json
import math
import os
import queue
import subprocess
import sys
import threading

import chess

HERE = os.path.dirname(os.path.abspath(__file__))
DEPTH, MULTIPV, CHECK_DEPTH = 16, 4, 18
FLOOR, NEAR, SINK, REFUTED = -30, 5, -46, -55     # centipawns, from the program's side
GAMBIT = 4e-4
SHARE = {"stockfish": 0.45, "theory": 0.30, "gambit": 0.25}
MAX_PLY = 30
START = chess.Board().epd()

# The first moves are set by hand, for variety; their values are checked as every other move's. With Black the weights follow
# trial games of the program at the A500's nodes a move against itself without a book. The engine with the network (900
# pairs) scored with the book after 1.e4 c6 0.58, 1...e5 0.58, 1...c5 0.54, 1...e6 0.47; after 1.d4 Nf6 0.51, 1...d5 0.39
# (without the book 0.49 and 0.39). The engine before it (1,200 pairs) had liked 1...c6 best as well, and 1.e4 e5 2.Nf3 d6
# least (0.32), which is left out.
# (the moves before: {move: weight})
FIRST = {
    (): {"e2e4": 12, "d2d4": 12, "c2c4": 4, "g1f3": 4},
    ("e2e4",): {"c7c6": 14, "c7c5": 6, "e7e5": 6, "e7e6": 4},
    ("e2e4", "e7e5", "g1f3"): {"b8c6": 8, "g8f6": 8},
    ("d2d4",): {"g8f6": 14, "d7d5": 5},
}


def own_rule(ply):
    """(moves at most, margin in centipawns) for the program's move at this ply"""
    return (3, 14) if ply < 6 else (2, 10) if ply < 12 else (1, 0)


class Position:
    """A position and its legal moves' positions, remembered: python-chess is slow."""
    known = {}

    def __init__(self, epd):
        self.board = chess.Board(epd + " 0 1")
        self.after = {}

    @classmethod
    def step(cls, epd, uci):
        p = cls.known.get(epd)
        if p is None:
            p = cls.known[epd] = cls(epd)
        if uci not in p.after:
            m = chess.Move.from_uci(uci)
            if m not in p.board.legal_moves:
                raise SystemExit("makebook: illegal move %s in %s" % (uci, epd))
            p.board.push(m)
            p.after[uci] = p.board.epd()
            p.board.pop()
        return p.after[uci]


def read_lines(name):
    """the lines of theory.txt or gambits.txt as {epd: Counter of moves}"""
    out = collections.defaultdict(collections.Counter)
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue
            b = chess.Board()
            for san in line.partition(": ")[2].split():
                m = b.parse_san(san)
                out[b.epd()][m.uci()] += 1
                b.push(m)
    return out


def read_json(path):
    out = {}
    if path and os.path.exists(path):
        op = gzip.open if path.endswith(".gz") else open
        with op(path, "rt", encoding="utf-8") as f:
            for line in f:
                if line.endswith("\n"):
                    r = json.loads(line)
                    out[r["epd"]] = r["pv"]
    return out


class Tree:
    """The book as far as the scores go: self.moves {epd: {uci: (value, weight)}}, self.wanted [(chance, epd)]."""

    def __init__(self, scores, checks, theory, gambits, limit, cut=()):
        self.cut = cut                  # {(epd, move)}: moves taken out because of a circle
        self.scores, self.checks, self.theory, self.gambits, self.limit = scores, checks, theory, gambits, limit
        self.moves, self.chance, self.ply, self.colour, self.refused = {}, {}, {}, {}, 0
        self.wanted = collections.defaultdict(float)
        first = {}
        for line, moves in FIRST.items():
            epd = START
            for u in line:
                epd = Position.step(epd, u)
            first[epd] = moves
        self.first = first
        for colour in (chess.WHITE, chess.BLACK):
            self.grow(colour)

    def value(self, epd, uci):
        """a move's value for its mover: Stockfish's score of the position after it, or None if not searched yet"""
        after = Position.step(epd, uci)
        if after in self.checks:
            return -self.checks[after][0][1]
        return -self.scores[after][0][1] if after in self.scores and self.scores[after] else None

    def replies(self, epd):
        parts = {}
        pv = self.scores[epd]
        if pv:
            parts["stockfish"] = {u: math.exp((s - pv[0][1]) / 20) for u, s in pv if s >= pv[0][1] - 60}
        for name, book in (("theory", self.theory), ("gambit", self.gambits)):
            if epd in book:
                parts[name] = book[epd]
        whole = sum(SHARE[n] for n in parts)
        out = collections.defaultdict(float)
        for n, d in parts.items():
            s = sum(d.values())
            for u, w in d.items():
                out[u] += SHARE[n] / whole * w / s
        return out

    def refuted(self, epd, uci):
        """does a reply in the tree leave the program below the floor?"""
        after = Position.step(epd, uci)
        if after not in self.scores:
            return False
        for u in self.replies(after):
            nxt = self.scores.get(Position.step(after, u))
            if nxt and nxt[0][1] < REFUTED:
                return True
        return False

    def grow(self, colour):
        level = {START: 1.0}
        for ply in range(MAX_PLY):
            nxt = collections.defaultdict(float)
            for epd, p in sorted(level.items(), key=lambda x: (-x[1], x[0])):
                if p < self.limit:
                    continue
                if epd not in self.scores:
                    self.wanted[epd] = max(self.wanted[epd], p)
                    continue
                if (ply % 2 == 0) == (colour == chess.WHITE):
                    for u, w in self.own(epd, p, ply).items():
                        nxt[Position.step(epd, u)] += p * w
                else:
                    for u, w in self.replies(epd).items():
                        after = Position.step(epd, u)
                        q = p * w
                        if u in self.gambits.get(epd, ()):
                            q = max(q, GAMBIT)
                        nxt[after] += q
            level = nxt

    def own(self, epd, p, ply):
        """the program's moves here with their shares; notes the searches still wanted"""
        most, margin = own_rule(ply)
        if epd in self.first:
            ask = list(self.first[epd])
        else:
            pv = self.scores[epd]
            ask = [u for u, s in pv if s >= pv[0][1] - margin - 5][:most + 1] if pv else []
            if most == 1:
                ask = ask[:1] if self.good(epd, ask[:1]) else [u for u, s in pv if s >= pv[0][1] - 20][:3]
        have, missing = {}, False
        for u in ask:
            if chess.Move.from_uci(u).promotion:
                continue
            v = self.value(epd, u)
            if v is None:
                self.wanted[Position.step(epd, u)] = max(self.wanted[Position.step(epd, u)], p)
                missing = True
            elif v < SINK or (epd, u) in self.cut or self.refuted(epd, u):
                self.refused += 1
            else:
                have[u] = v
        if not have or (missing and epd not in self.first):
            return {}
        best = max(have.values())
        if epd in self.first:
            weight = {u: self.first[epd][u] for u in have}
        else:
            low = min(FLOOR, best - NEAR)
            keep = sorted((u for u in have if have[u] >= max(best - margin, low)), key=lambda u: (-have[u], u))[:most]
            weight = {u: max(1, round(12 * math.exp((have[u] - best) / 10))) for u in keep}
        if epd not in self.moves:
            self.moves[epd] = {u: (have[u], w) for u, w in weight.items()}
            self.ply[epd], self.colour[epd] = ply, ply % 2
        self.chance[epd] = self.chance.get(epd, 0) + p
        s = sum(weight.values())
        return {u: w / s for u, w in weight.items()}

    def good(self, epd, moves):
        for u in moves:
            v = self.value(epd, u)
            if v is not None and (v < SINK or (epd, u) in self.cut or self.refuted(epd, u)):
                return False
        return True

    def entries(self):
        return sum(len(m) for m in self.moves.values())


class Stockfish:
    def __init__(self, path, depth, multipv):
        self.p = subprocess.Popen(["nice", "-n", "10", path], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
                                  bufsize=1)
        self.depth = depth
        self.send("uci")
        name = [l for l in self.until("uciok") if l.startswith("id name")][0]
        if name != "id name Stockfish 19":
            raise SystemExit("makebook: %s, not Stockfish 19" % name)
        for o, v in (("Threads", 1), ("Hash", 32), ("MultiPV", multipv)):
            self.send("setoption name %s value %d" % (o, v))

    def send(self, s):
        self.p.stdin.write(s + "\n")
        self.p.stdin.flush()

    def until(self, word):
        out = []
        while True:
            line = self.p.stdout.readline()
            if not line:
                raise RuntimeError("Stockfish has ended")
            out.append(line.strip())
            if out[-1].startswith(word):
                return out

    def search(self, epd):
        self.send("ucinewgame")
        self.send("isready")
        self.until("readyok")
        self.send("position fen %s 0 1" % epd)
        self.send("go depth %d" % self.depth)
        best = {}
        for l in self.until("bestmove"):
            t = l.split()
            if t[0] != "info" or "pv" not in t or "lowerbound" in t or "upperbound" in t:
                continue
            i = t.index("score")
            s = int(t[i + 2])
            if t[i + 1] == "mate":
                s = 10000 - s if s > 0 else -10000 - s
            best[int(t[t.index("multipv") + 1])] = (int(t[t.index("depth") + 1]), t[t.index("pv") + 1], s)
        return [[u, s] for _, (d, u, s) in sorted(best.items())]


def search_all(todo, path, jobs, depth, multipv, sink, engines):
    """searches the positions of todo with `jobs` processes; sink(epd, pv) from this thread"""
    while len(engines) < jobs:
        engines.append(Stockfish(path, depth, multipv))
    ask, done = queue.Queue(), queue.Queue()
    for e in todo:
        ask.put(e)

    def work(sf):
        while True:
            try:
                e = ask.get_nowait()
            except queue.Empty:
                return
            done.put((e, sf.search(e)))
    for sf in engines[:jobs]:
        threading.Thread(target=work, args=(sf,), daemon=True).start()
    for _ in todo:
        sink(*done.get(timeout=900))


def late(until):
    if not until:
        return False
    now = datetime.datetime.now(datetime.timezone.utc)
    h, m = map(int, until.split(":"))
    return 0 <= (now.hour * 60 + now.minute) - (h * 60 + m) < 720


def circle(tree):
    """a move of the book by which a game can come back to a position it has had, or None"""
    after = {}
    for epd, moves in tree.moves.items():
        for u in moves:
            b = chess.Board(Position.step(epd, u) + " 0 1")
            for m in list(b.legal_moves):
                if b.is_irreversible(m):
                    continue
                b.push(m)
                if b.epd() in tree.moves:
                    after.setdefault(epd, []).append((u, b.epd()))
                b.pop()
    state = {}
    for root in sorted(after):
        if root in state:
            continue
        state[root], path = 1, [(root, iter(after[root]), None)]
        while path:
            epd, it, _ = path[-1]
            for u, n in it:
                if state.get(n) == 1:   # the circle is the path from n to here; its rarest position gives way
                    i = [x[0] for x in path].index(n)
                    ring = [(path[k][0], path[k + 1][2]) for k in range(i, len(path) - 1)] + [(epd, u)]
                    return min(ring, key=lambda x: (tree.chance[x[0]], x))
                if n not in state and n in after:
                    state[n] = 1
                    path.append((n, iter(after[n]), u))
                    break
            else:
                state[epd] = 2
                path.pop()
    return None


def limit_for(scores, checks, theory, gambits, entries, cut=()):
    """the largest tree of at most `entries` moves"""
    lo, hi = 1e-7, 1.0
    tree = None
    for _ in range(18):
        mid = math.sqrt(lo * hi)
        t = Tree(scores, checks, theory, gambits, mid, cut)
        if t.entries() > entries:
            lo = mid
        else:
            hi, tree = mid, t
    return tree


def finished(scores, checks, theory, gambits, entries):
    """the largest book of at most `entries` moves without circles, and the moves taken out for that"""
    cut = set()
    while True:
        t = limit_for(scores, checks, theory, gambits, entries, cut)
        c = circle(t)
        if not c:
            return t, cut
        cut.add(c)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("what", choices=("gather", "check", "build"))
    ap.add_argument("--scores", required=True)
    ap.add_argument("--checks")
    ap.add_argument("--stockfish")
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--entries", type=int, default=6000)
    ap.add_argument("--until")
    ap.add_argument("--out")
    a = ap.parse_args()
    theory, gambits = read_lines("theory.txt"), read_lines("gambits.txt")
    scores = read_json(a.scores)
    checks = read_json(a.checks) if a.checks else {}
    engines = []

    if a.what == "gather":
        out = open(a.scores, "a", encoding="utf-8")

        def sink(epd, pv):
            scores[epd] = pv
            out.write(json.dumps({"epd": epd, "pv": pv}) + "\n")
            out.flush()
        while not late(a.until):
            t = Tree(scores, {}, theory, gambits, 1e-6)
            want = sorted(t.wanted.items(), key=lambda x: (-x[1], x[0]))
            # the entries whose chance is not below the first position still missing: the book that is complete now
            top = want[0][1] if want else 0
            full = sum(len(m) for e, m in t.moves.items() if t.chance[e] >= top)
            print("%s positions %d wanted %d chance %.2e complete %d of %d" % (
                datetime.datetime.now(datetime.timezone.utc).strftime("%H:%MZ"), len(scores), len(want), top, full,
                a.entries), flush=True)
            if not want or full >= a.entries:
                break
            search_all([e for e, _ in want[:max(8 * a.jobs, min(200, len(scores) // 25))]], a.stockfish, a.jobs, DEPTH, MULTIPV, sink, engines)
        return 0

    if a.what == "check":
        out = open(a.checks, "a", encoding="utf-8")

        def sink2(epd, pv):
            checks[epd] = pv
            out.write(json.dumps({"epd": epd, "pv": pv}) + "\n")
            out.flush()
        while not late(a.until):
            t, _ = finished(scores, checks, theory, gambits, a.entries)
            todo = [(t.chance[e], Position.step(e, u)) for e, m in t.moves.items() for u in m]
            todo = [c for _, c in sorted(todo, key=lambda x: (-x[0], x[1])) if c not in checks]
            print("%s moves %d still to check %d" % (datetime.datetime.now(datetime.timezone.utc).strftime("%H:%MZ"),
                                                     t.entries(), len(todo)), flush=True)
            if not todo:
                break
            search_all(list(dict.fromkeys(todo))[:300], a.stockfish, a.jobs, CHECK_DEPTH, 1, sink2, engines)
        return 0

    t, cut = finished(scores, checks, theory, gambits, a.entries)
    with open(a.out, "w", encoding="utf-8") as f:
        for epd in sorted(t.moves):
            for u, (v, w) in sorted(t.moves[epd].items()):
                f.write("%s 0 1;%s;%d\n" % (epd, u, w))
    plies = collections.Counter()
    for e, m in t.moves.items():
        plies[t.ply[e]] += len(m)
    print("makebook: %d moves taken out because of circles" % len(cut))
    print("makebook: %d positions, %d moves (%d positions with a choice), chance down to %.1e; moves at each ply: %s" % (
        len(t.moves), t.entries(), sum(len(m) > 1 for m in t.moves.values()), t.limit,
        " ".join("%d:%d" % x for x in sorted(plies.items()))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
