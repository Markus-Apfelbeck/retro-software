#!/usr/bin/env python3
"""grow.py MINUTES: an opening tree from Karl's own searches, grown from the starting position; needs python-chess.

Reads and extends tree.jsonl beside it; the program is `karl` there. A file STOP ends the run after the position at hand.

No game, book or score of another program enters. To open a position means: every legal move is played and the position after it searched with
SHORT nodes; the best WIDE of them, within GAP of the best, once more with LONG. A move's value is the negated score, and once
the position after it is open too, the negated best value there (minimax). Next to be opened is always the unopened position that is cheapest to
reach from the start: PLY for each half-move and the centipawns by which each move on the way falls short of the best one there. So the
main lines grow long, and second-best moves are followed for a while, as an opponent may choose them.
A position is known by its place, its rights and its ply, so transpositions meet and no line runs in a circle.
"""
import heapq, json, os, sys, time
import chess, chess.engine
H = os.path.dirname(os.path.abspath(__file__)); T = H + "/tree.jsonl"
SHORT, LONG, WIDE, GAP, PLY, FOLLOW = 20000, 600000, 6, 80, 10, 60
key = lambda b: "%s %d" % (b.epd(), b.ply())
tree = {}       # key -> {move: [score, nodes, key of the position after it]}, the scores for the side to move
if os.path.exists(T):
    for l in open(T):
        r = json.loads(l); tree[r["at"]] = r["moves"]
eng = chess.engine.SimpleEngine.popen_uci(H + "/karl"); eng.configure({"Hash": 32})


def score(b, nodes):
    """Karl's score of the position for the side that moved into it."""
    if b.is_checkmate(): return 30000
    if b.is_game_over(claim_draw=True): return 0
    return -eng.analyse(b, chess.engine.Limit(nodes=nodes), game=object())["score"].relative.score(mate_score=30000)


def open_position(b):
    m = {}
    for mv in b.legal_moves:
        b.push(mv); m[mv.uci()] = [score(b, SHORT), SHORT, key(b)]; b.pop()
    order = sorted(m, key=lambda u: -m[u][0]); top = m[order[0]][0]
    for u in order[:WIDE]:
        if m[u][0] >= top - GAP:
            b.push_uci(u); m[u][:2] = [score(b, LONG), LONG]; b.pop()
    return m


def values():
    """Minimax over the tree, the latest plies first; move values by position."""
    v = {}
    for k in sorted(tree, key=lambda k: -int(k.rsplit(" ", 1)[1])):
        v[k] = {u: (-max(v[c].values()) if c in v else s) for u, (s, n, c) in tree[k].items() if n == LONG or c in v}
    return v


def cheapest(v, root):
    heap, seen = [(0, root)], set()
    while heap:
        c, k = heapq.heappop(heap)
        if k in seen: continue
        seen.add(k)
        if k not in v: return c, k
        best = max(v[k].values())
        for u, x in v[k].items():
            if best - x <= FOLLOW: heapq.heappush(heap, (c + PLY + best - x, tree[k][u][2]))
    return None


if __name__ == "__main__":
    end = time.time() + 60 * float(sys.argv[1]); root = key(chess.Board()); n = 0
    with open(T, "a") as f:
        while time.time() < end and not os.path.exists(H + "/STOP"):
            c, k = cheapest(values(), root); epd, ply = k.rsplit(" ", 1); b = chess.Board(); b.set_epd(epd); b.fullmove_number = int(ply) // 2 + 1
            assert key(b) == k; tree[k] = open_position(b); n += 1
            f.write(json.dumps({"at": k, "cost": c, "moves": tree[k]}) + "\n"); f.flush()
    v = values()[root]; print(time.strftime("%H:%M", time.gmtime()), n, "opened,", len(tree), "in all, last cost", c, sorted(((x, u) for u, x in v.items()), reverse=True)[:6], flush=True)
    eng.quit()
