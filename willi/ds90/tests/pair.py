"""pair.py NODES-OLD NODES-NEW PAIRS OUT: the DS90's former engine (Willi I) against the DS90 build's engine, both in the DS90's
configuration, on the host, each with the nodes it searches on the DS90 in the time of a move; every opening twice with colours swapped.
It played the match of 20 Dec 2026 (Willi II light; MEASUREMENTS.md, "Willi II light and II.1 light on the DS90"). Those builds look at
their node limit every 32 nodes, so a search may run up to 31 nodes past its budget; the figure for Willi II.1 light was measured with
the self-play harness and an exact node stop. Needs python-chess and the two builds of build.sh (build-willi1-dnix, build-dnix):

  python3 ds90/tests/pair.py 3670 4800 100 pair.json

Our own code, MIT licence."""
import concurrent.futures as cf, json, math, os, random, sys
import chess, chess.engine

W = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BIN = {"today": W + "/build-willi1-dnix/willi", "new": W + "/build-dnix/willi"}


def opening(seed):
    """Eight random plies, neither side a pawn's worth ahead by a 20,000-node look of the new engine."""
    rnd = random.Random(seed)
    while True:
        b = chess.Board()
        for _ in range(8):
            ms = list(b.legal_moves)
            if not ms:
                break
            b.push(rnd.choice(ms))
        else:
            if not b.is_game_over():
                with chess.engine.SimpleEngine.popen_uci([BIN["new"], "uci"] if UCIARG else BIN["new"]) as e:
                    s = e.analyse(b, chess.engine.Limit(nodes=20000))["score"].white().score(mate_score=10000)
                if abs(s) <= 80:
                    return [m.uci() for m in b.move_stack]


def game(job):
    i, white, line = job
    b = chess.Board()
    for u in line:
        b.push_uci(u)
    es = {n: chess.engine.SimpleEngine.popen_uci([BIN[n], "uci"] if UCIARG else BIN[n]) for n in BIN}
    nodes = {n: [] for n in BIN}
    try:
        while not b.is_game_over(claim_draw=True) and b.ply() < 400:
            n = white if b.turn else ("new" if white == "today" else "today")
            r = es[n].play(b, chess.engine.Limit(nodes=BUDGET[n]), info=chess.engine.INFO_BASIC, game=i)
            nodes[n].append(r.info.get("nodes", 0))
            b.push(r.move)
    finally:
        for e in es.values():
            e.quit()
    res = b.result(claim_draw=True)
    s = {"1-0": 1.0, "0-1": 0.0}.get(res, 0.5)
    return {"game": i, "white": white, "line": line, "moves": [m.uci() for m in b.move_stack], "result": res, "new": s if white == "new" else 1 - s,
            "nodes": {n: round(sum(v) / max(1, len(v))) for n, v in nodes.items()}}


UCIARG = False
BUDGET = {"today": int(sys.argv[1]), "new": int(sys.argv[2])}
if __name__ == "__main__":
    pairs, out = int(sys.argv[3]), sys.argv[4]
    with cf.ThreadPoolExecutor(3) as ex:
        lines = list(ex.map(opening, range(1220000, 1220000 + pairs)))
        rs = list(ex.map(game, [(2 * k + s, ("new", "today")[s], l) for k, l in enumerate(lines) for s in (0, 1)]))
    json.dump({"budget": BUDGET, "games": rs}, open(out, "w"))
    two = [(rs[2 * k]["new"] + rs[2 * k + 1]["new"]) / 2 for k in range(pairs)]
    m = sum(two) / pairs
    se = math.sqrt(sum((x - m) ** 2 for x in two) / (pairs - 1) / pairs)
    elo = lambda p: -400 * math.log10(1 / min(max(p, 1e-6), 1 - 1e-6) - 1)
    print(f"new {sum(two) * 2:g} of {2 * pairs} ({100 * m:.1f} %), Elo {elo(m):+.0f} [{elo(m - 1.96 * se):+.0f}, {elo(m + 1.96 * se):+.0f}], mean nodes "
          + str({n: round(sum(r['nodes'][n] for r in rs) / len(rs)) for n in BIN}))
