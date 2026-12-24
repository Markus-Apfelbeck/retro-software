#!/usr/bin/env python3
"""provebook: what the opening book of the A500 program does, looked at from the finished file.

  python3 provebook.py BOOK.lines BOOKTOOL BOOKFILE [--checks FILE] [--games N]

The book is the set of its positions, so its lines are the games it can play: from the initial position the program's
moves are the book's and the opponent's every legal move, until a position is not in the book any more. All of
those games are walked, once per position and colour.

  legal        every move of the list is legal where it stands (python-chess), and the file answers each position with
               exactly the list's moves (booktool probe, the program's reader, with seeds enough to see them all)
  reached      every position of the book comes up in such a game
  orders       the positions reached by more than one order of moves, and by orders the list was not built from
  no circle    no game can come back to a position it has had: the book alone never repeats
  ways out     the exits: positions after a book move from which a legal reply leads out of the book; with --checks,
               Stockfish 19's scores of the positions after every book move, from the program's side
  games        N drawn games against an opponent that plays Stockfish's replies by chance: how many are different

Our own code, MIT licence.
"""
import argparse
import collections
import json
import random
import statistics
import subprocess
import sys

import chess

import makebook


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("lines")
    ap.add_argument("booktool")
    ap.add_argument("book")
    ap.add_argument("--checks")
    ap.add_argument("--scores")
    ap.add_argument("--games", type=int, default=2000)
    a = ap.parse_args()
    fails = 0
    book = collections.defaultdict(dict)
    for line in open(a.lines, encoding="utf-8"):
        fen, uci, w = line.strip().split(";")
        b = chess.Board(fen)
        if chess.Move.from_uci(uci) not in b.legal_moves:
            print("FAIL illegal %s in %s" % (uci, fen))
            fails += 1
        book[b.epd()][uci] = int(w)
    print("legal: %d moves in %d positions, %d illegal" % (sum(map(len, book.values())), len(book), fails))

    tool = subprocess.Popen([a.booktool, "probe", a.book], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    ask, order = [], []
    for epd, moves in book.items():
        for s in range(1 if len(moves) == 1 else 150):
            ask.append("seed %d\n%s 0 1\n" % (s, epd))
            order.append(epd)
    answers = tool.communicate("".join(ask))[0].split()
    seen = collections.defaultdict(set)
    for epd, m in zip(order, answers):
        seen[epd].add(m)
    other = [e for e in book if seen[e] - set(book[e])]
    short = [e for e in book if set(book[e]) - seen[e]]
    print("file: positions answered with a move not in the list %d; positions where 150 draws did not show every move %d"
          % (len(other), len(short)))
    fails += len(other)

    # the walk: for each colour of the program, every position of a game inside the book
    parents = {True: collections.defaultdict(set), False: collections.defaultdict(set)}
    exits, edges = {}, {True: {}, False: {}}
    ends = replies_in = 0
    for colour in (True, False):
        todo = [chess.Board().epd()]
        met = set(todo)
        if not colour:                      # the opponent begins
            b = chess.Board()
            todo = []
            for m in b.legal_moves:
                b.push(m)
                if b.epd() in book:
                    todo.append(b.epd())
                    parents[colour][b.epd()].add("start")
                b.pop()
            met = set(todo)
        while todo:
            epd = todo.pop()
            out = edges[colour][epd] = []
            for uci in book[epd]:
                b = chess.Board(epd + " 0 1")
                b.push_uci(uci)
                after, inside, n = b.epd(), 0, 0
                for m in list(b.legal_moves):
                    n += 1
                    b.push(m)
                    e = b.epd()
                    b.pop()
                    if e in book:
                        inside += 1
                        out.append(e)
                        parents[colour][e].add(epd + uci + m.uci())
                        if e not in met:
                            met.add(e)
                            todo.append(e)
                replies_in += inside
                if inside < n:
                    exits[after] = (epd, uci)
                if not inside:
                    ends += 1
        print("reached with %s: %d positions; by more than one order of moves %d" % (
            "White" if colour else "Black", len(met), sum(len(parents[colour][e]) > 1 for e in met)))
    whole = set(edges[True]) | set(edges[False])
    print("reached: %d of %d" % (len(whole), len(book)))
    fails += len(book) - len(whole)

    for colour in (True, False):            # a circle: depth-first, a position met again while still open
        state, circles = {}, 0
        for root in edges[colour]:
            if root in state:
                continue
            stack = [(root, iter(edges[colour][root]))]
            state[root] = 1
            while stack:
                e, it = stack[-1]
                for n in it:
                    if state.get(n) == 1:
                        circles += 1
                    elif n not in state:
                        state[n] = 1
                        stack.append((n, iter(edges[colour][n])))
                        break
                else:
                    state[e] = 2
                    stack.pop()
        print("circles with %s: %d" % ("White" if colour else "Black", circles))
        fails += circles

    print("ways out: %d positions after a book move, %d of them with no reply in the book" % (len(exits), ends))
    if a.checks:
        checks = makebook.read_json(a.checks)
        v = sorted(-checks[e][0][1] for e in exits if e in checks and checks[e])
        n = len(v)
        print("Stockfish 19, depth %d, the program's side: %d of %d searched; lowest %d, 1 %% %d, 5 %% %d, median %d, "
              "mean %.1f, 95 %% %d; below -30: %d, below -35: %d, below -40: %d" % (
                  makebook.CHECK_DEPTH, n, len(exits), v[0], v[n // 100], v[n // 20], v[n // 2], statistics.mean(v),
                  v[-n // 20], sum(x < -30 for x in v), sum(x < -35 for x in v), sum(x < -40 for x in v)))
        for name, turn in (("White", " b "), ("Black", " w ")):
            s = [-checks[e][0][1] for e in exits if turn in e and e in checks and checks[e]]
            print("  the program with %s: %d, mean %.1f, lowest %d" % (name, len(s), statistics.mean(s), min(s)))
    if a.scores:
        scores = makebook.read_json(a.scores)
        tree = makebook.Tree(scores, {}, makebook.read_lines("theory.txt"), makebook.read_lines("gambits.txt"), 1)
        rng = random.Random(2026)
        for colour in (True, False):
            games, length = collections.Counter(), []
            for _ in range(a.games):
                epd, moves = chess.Board().epd(), []
                while True:
                    if (len(moves) % 2 == 0) == colour:
                        if epd not in book:
                            break
                        c = book[epd]
                    else:
                        if epd not in scores:
                            break
                        c = tree.replies(epd)
                    u = rng.choices(list(c), list(c.values()))[0]
                    moves.append(u)
                    epd = makebook.Position.step(epd, u)
                games[tuple(moves)] += 1
                length.append((len(moves) + colour) // 2)
            print("games with %s: %d drawn, %d different, the most frequent %d times; book moves a game: mean %.1f, "
                  "from %d to %d" % ("White" if colour else "Black", a.games, len(games), max(games.values()),
                                     statistics.mean(length), min(length), max(length)))
    print("provebook: %s" % ("PASS" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
