#!/usr/bin/env python3
"""test: the A500 program's game, every kind of move in both colours and every end of a game.

  python3 amiga/test.py PROGRAM [RUNNER]

PROGRAM is the front end built for a host (cc ... amiga/a500.c c/*.c) or, with RUNNER (the
68000 model of tools/m68k-run), build.py's willi-m68k.elf: the same C as the A500's program, on
the 68000 with its routines. Each case types its commands at "willi play" as the console would
and reads what the program prints:

  moves   from a position, with the engine playing neither side, the player's move and the
          position after it (FEN): quiet, capture, single and double step, en passant, both
          castlings, the four promotions and two capturing promotions, for White and for Black;
          an illegal castling (through an attacked square) and an impossible move refused
  engine  the engine's own move of a kind, where it is the only move or the clear one: en passant
          for each colour (the only legal move), a promotion for each colour
  ends    checkmate for each colour, stalemate, threefold repetition, the fifty-move rule and
          insufficient material, each announced with its result
  board   the drawn board ("willi board" on screen_script.c's picture in memory): moves by clicks for
          both sides, the board turned when the engine has White, a promotion's choice by click, by
          key and given up, a refused move, the end of a game, the menu with all it holds, moves typed
          with a correction; and after every one of them the picture, drawn square by square as it
          changed, is the picture drawn afresh
  ponder  thinking on the player's time, at a fixed depth: a game in which every reply is the expected
          one has the moves and nodes of the same game with the option off; games of more than 50
          replies in all that are expected and unexpected in turn, answered each time, end in the
          position that their moves lead to; the switch on the drawn board
  book    the opening book (amiga/willi.book, book.c): its moves are those of tools/book/book.lines, by
          any order of moves; the same seed gives the same choice; "book off" and a missing file leave
          the program without it

Our own code, MIT licence.
"""
import os
import re
import subprocess
import sys
import tempfile

START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
CASTLE = "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R %s KQkq - 0 1"
PROMO_W = "1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1"
PROMO_B = "4k3/8/8/8/8/8/p7/1N2K3 b - - 0 1"

# (position, move, the position after it as the program prints it; None: refused)
MOVES = [
    (START, "g1f3", "rnbqkbnr/pppppppp/8/8/8/5N2/PPPPPPPP/RNBQKB1R b KQkq - 1 1"),
    (START, "e2e3", "rnbqkbnr/pppppppp/8/8/8/4P3/PPPP1PPP/RNBQKBNR b KQkq - 0 1"),
    (START, "e2e4", "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1"),
    ("rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 2", "e4d5",
     "rnbqkbnr/ppp1pppp/8/3P4/8/8/PPPP1PPP/RNBQKBNR b KQkq - 0 2"),
    ("rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3", "e5f6",
     "rnbqkbnr/ppp1p1pp/5P2/3p4/8/8/PPPP1PPP/RNBQKBNR b KQkq - 0 3"),
    (CASTLE % "w", "e1g1", "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R4RK1 b kq - 1 1"),
    (CASTLE % "w", "e1c1", "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/2KR3R b kq - 1 1"),
    (PROMO_W, "a7a8q", "Qn2k3/8/8/8/8/8/8/4K3 b - - 0 1"),
    (PROMO_W, "a7a8r", "Rn2k3/8/8/8/8/8/8/4K3 b - - 0 1"),
    (PROMO_W, "a7a8b", "Bn2k3/8/8/8/8/8/8/4K3 b - - 0 1"),
    (PROMO_W, "a7a8n", "Nn2k3/8/8/8/8/8/8/4K3 b - - 0 1"),
    (PROMO_W, "a7b8q", "1Q2k3/8/8/8/8/8/8/4K3 b - - 0 1"),
    (PROMO_W, "A7B8N", "1N2k3/8/8/8/8/8/8/4K3 b - - 0 1"),
    ("rnbqkbnr/pppppppp/8/8/8/5N2/PPPPPPPP/RNBQKB1R b KQkq - 1 1", "g8f6",
     "rnbqkb1r/pppppppp/5n2/8/8/5N2/PPPPPPPP/RNBQKB1R w KQkq - 2 2"),
    ("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1", "e7e6",
     "rnbqkbnr/pppp1ppp/4p3/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2"),
    ("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1", "e7e5",
     "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2"),
    ("rnbqkbnr/pppp1ppp/8/4p3/3P4/8/PPP1PPPP/RNBQKBNR b KQkq d3 0 2", "e5d4",
     "rnbqkbnr/pppp1ppp/8/8/3p4/8/PPP1PPPP/RNBQKBNR w KQkq - 0 3"),
    ("rnbqkbnr/pppp1ppp/8/8/3Pp3/8/PPP1PPPP/RNBQKBNR b KQkq d3 0 3", "e4d3",
     "rnbqkbnr/pppp1ppp/8/8/8/3p4/PPP1PPPP/RNBQKBNR w KQkq - 0 4"),
    (CASTLE % "b", "e8g8", "r4rk1/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQ - 1 2"),
    (CASTLE % "b", "e8c8", "2kr3r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQ - 1 2"),
    (PROMO_B, "a2a1q", "4k3/8/8/8/8/8/8/qN2K3 w - - 0 2"),
    (PROMO_B, "a2a1r", "4k3/8/8/8/8/8/8/rN2K3 w - - 0 2"),
    (PROMO_B, "a2a1b", "4k3/8/8/8/8/8/8/bN2K3 w - - 0 2"),
    (PROMO_B, "a2a1n", "4k3/8/8/8/8/8/8/nN2K3 w - - 0 2"),
    (PROMO_B, "a2b1q", "4k3/8/8/8/8/8/8/1q2K3 w - - 0 2"),
    (PROMO_B, "a2b1n", "4k3/8/8/8/8/8/8/1n2K3 w - - 0 2"),
    ("r3k2r/pppppppp/5r2/8/8/8/PPPPP1PP/R3K2R w KQkq - 0 1", "e1g1", None),
    ("r3k2r/pppppppp/5r2/8/8/8/PPPPP1PP/R3K2R w KQkq - 0 1", "e1c1",
     "r3k2r/pppppppp/5r2/8/8/8/PPPPP1PP/2KR3R b kq - 1 1"),
    ("r3k2r/ppppp1pp/8/8/8/5R2/PPPPPPPP/R3K2R b KQkq - 0 1", "e8g8", None),
    (START, "e2e5", None),
]

# (position, the engine's move): the engine to move, at depth 3
ENGINE = [
    ("7k/5n2/bp3n2/2pP4/3K4/r7/8/8 w - c6 0 1", "d5c6"),          # en passant, the only move
    ("8/8/R7/3k4/2Pp4/BP3N2/5N2/7K b - c3 0 1", "d4c3"),
    ("8/4P3/8/8/8/6p1/5k2/7K w - - 0 1", "e7e8q"),               # a promotion, the only moves
    ("7k/5K2/6P1/8/8/8/4p3/8 b - - 0 1", "e2e1q"),
]

# (position, the engine's move): a lost endgame where the iterations run to depth 119 at once. Each
# PV node without a table move searches itself again two plies shallower (IID), so such a search
# stacks about 4.5 KB a level; a game of the gate on 20 Dec 2026 stopped here when the A500's
# 96 KB stack ran out. With the floor (search.c, search_stack_floor) the program answers.
DEEP = [
    ("8/8/p4k2/P1p5/n1P5/5p1b/2p1r3/6K1 w - - 0 70", "g1h1"),   # its only move
    ("8/6p1/8/5p1p/8/2Q4P/r1p2PP1/k1K5 b - - 1 50", "a2b2"),
]

# (position, the players' moves, what the program announces)
ENDS = [
    (START, "f2f3 e7e5 g2g4 d8h4", "0-1, checkmate"),
    (START, "e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7", "1-0, checkmate"),
    ("k7/8/8/2Q5/8/8/8/7K w - - 0 1", "c5b6", "1/2-1/2, stalemate"),
    (START, "g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8", "1/2-1/2, threefold repetition"),
    ("4k3/8/8/8/8/8/8/R3K3 w - - 99 60", "a1a2", "1/2-1/2, fifty moves"),
    ("4k3/8/8/8/8/8/3p4/4KB2 w - - 0 1", "e1d2", "1/2-1/2, insufficient material"),
]


MENU = "menu"
DOWN = "keys }"


def click(square, flip=False):
    """The script's line for a click in the middle of a square (view.c's layout)."""
    column, row = ord(square[0]) - 97, 8 - int(square[1])
    if flip:
        column, row = 7 - column, 7 - row
    return "click %d %d" % (12 + 28 * column + 14, 3 + 28 * row + 14)


# (what, the script, the position it ends in, the bottom line at the end)
BOARD = [
    ("a capture by two clicks",
     ["type fen k7/8/8/8/8/6r1/7P/7K w - - 0 1", click("h2"), click("g3")],
     "k7/8/8/8/8/6P1/8/7K b - - 0 1", "Black to move: _"),
    ("another piece chosen, then a capture", ["type fen " + MOVES[3][0], click("g1"), click("e4"), click("d5")],
     MOVES[3][2], "Black to move: _"),
    ("a piece put back by a second click", [click("g1"), click("g1"), click("f3")], START, "White to move: _"),
    ("Black's move", ["type fen " + MOVES[14][0], click("e7"), click("e6")], MOVES[14][2],
     "White to move: _"),
    ("castling: the king's two squares", ["type fen " + CASTLE % "w", click("e1"), click("g1")],
     "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R4RK1 b kq - 1 1", "Black to move: _"),
    ("an illegal move refused", [click("e2"), click("e5")], START, "e2e5: not a legal move here"),
    ("a promotion, the rook clicked", ["type fen " + PROMO_W, click("a7"), click("a8"), click("d5")],
     "Rn2k3/8/8/8/8/8/8/4K3 b - - 0 1", "Black to move: _"),
    ("a promotion, n typed", ["type fen " + PROMO_W, click("a7"), click("b8"), "keys N"],
     "1N2k3/8/8/8/8/8/8/4K3 b - - 0 1", "1/2-1/2, insufficient material."),
    ("a promotion of Black's, the queen clicked", ["type fen " + PROMO_B, click("a2"), click("b1"), click("c5")],
     "4k3/8/8/8/8/8/8/1q2K3 w - - 0 2", "White to move: _"),
    ("a promotion given up", ["type fen " + PROMO_W, click("a7"), click("a8"), click("h1")], PROMO_W,
     "White to move: _"),
    ("typed, with Backspace and Esc", ["keys d2!", "type e2e<<e2<<2e4"], MOVES[2][2], "Black to move: _"),
    ("the end of a game", ["type " + m for m in "f2f3 e7e5 g2g4 d8h4".split()],
     "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3", "0-1, checkmate."),
    ("no move after the end", ["type " + m for m in "f2f3 e7e5 g2g4 d8h4".split()] + [click("a2"), click("a3")],
     "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3", "0-1, checkmate."),
    ("a long line shows its end", ["keys fen " + "8/" * 30], START, None),
]


def rows_down(n):
    return ["keys " + "}" * n, "type "]


# (what, the script after e2e4 by clicks, the position it ends in)
MENUS = [
    ("left again", [MENU, "keys !"], MOVES[2][2]),
    ("a new game with White", [MENU] + rows_down(0), START),
    ("a new game for two", [MENU] + rows_down(2), START),
    ("a move taken back", [MENU] + rows_down(3), START),
    ("the sides changed, the engine answers", [MENU] + rows_down(4) + ["type engine none", "type back"], MOVES[2][2]),
    ("time, thinking on your time, gambits, sound, tune, colours, the board turned twice",
     [MENU, "type }}}}}", "type }", "type }", "type }}}", "type }", "type }", "type }", MENU] + rows_down(13), MOVES[2][2]),
    ("the lesson step by step, once back", [MENU, "type }}}}}}}}", "keys   ", "keys <", "keys       ", "keys !"], MOVES[2][2]),
    ("two gambits by the cursor and a click on the list", [MENU, "type }}}}}}}}}", "type }", "keys             ", "type }", "keys   !", "keys !", "keys !"],
     MOVES[2][2]),
    ("the keys", [MENU, "type }}}}}}}}}}}}}}", "keys !", "keys !"], MOVES[2][2]),
]


def board_script(cmd, lines, side="none"):
    """The lines printed by "willi board"; each picture must be the one drawn afresh (command "board")."""
    script = []
    for line in lines:
        script += [line, "sum"]
    script += ["keys !", "type position", "type board", "sum", "type quit"]
    r = subprocess.run(cmd + ["board", "-d", "3", "-b", "off", "-c", side], input="\n".join(script) + "\n", capture_output=True,
                       text=True, timeout=3600)
    if r.returncode != 0:
        raise SystemExit("test.py: board ended with status %d\n%s%s" % (r.returncode, r.stdout[-400:], r.stderr))
    return r.stdout.split("\n")


HERE = os.path.dirname(os.path.abspath(__file__))
BOOK = os.path.join(HERE, "willi.book")
BOOK_LINES = os.path.join(HERE, "..", "tools", "book", "book.lines")
TWO_ORDERS = [("d2d4 g8f6 c2c4", "c2c4 g8f6 d2d4"), ("d2d4 d7d5 c2c4", "c2c4 d7d5 d2d4")]


def book_moves():
    """tools/book/book.lines as {the first four fields of a FEN: its moves}"""
    out = {}
    with open(BOOK_LINES, encoding="utf-8") as f:
        for line in f:
            fen, move, _ = line.split(";")
            out.setdefault(" ".join(fen.split()[:4]), set()).add(move)
    return out


def book_cases(cmd, report):
    lines = book_moves()
    start = " ".join(START.split()[:4])
    script = []
    for seed in range(1, 13):
        script += ["new", "engine none", "seed %d" % seed, "engine white"]
    first, again = ([l.split("Willi plays ", 1)[1] for l in play(cmd, script, BOOK).split("\n") if "Willi plays " in l]
                    for _ in range(2))
    names = [l.split()[0] for l in first]
    report(len(first) == 12 and all("(book)" in l for l in first) and set(names) <= lines[start],
           "book: White's first moves %s, all of the list" % " ".join(sorted(set(names))))
    report(first == again and len(set(names)) > 1, "book: the seed decides, and not always for the same move")
    for one, two in TWO_ORDERS:
        got = []
        for moves in (one, two):
            out = play(cmd, ["new", "engine none"] + moves.split() + ["book on", "seed 5", "go"], BOOK)
            got.append([l.split("Willi plays ", 1)[1] for l in out.split("\n") if "Willi plays " in l])
        report(got[0] == got[1] and len(got[0]) == 1 and "(book)" in got[0][0],
               "book: %s and %s are one position: %s" % (one, two, got[0]))
    out = play(cmd, ["book off", "e2e4"], BOOK)
    report("The opening book is off." in out and "Willi plays" in out and "(book)" not in out, "book: off")
    for what, lines in (("a position set up", ["fen " + START]), ("moves typed for both sides", ["engine none", "e2e4", "e7e5", "g1f3", "go"])):
        out = play(cmd, lines + (["go"] if lines[0].startswith("fen") else []), BOOK)
        report("Willi plays" in out and "(book)" not in out, "book: not asked after " + what)
    if len(cmd) == 1:                   # the model has no files
        whole = open(BOOK, "rb").read()
        with tempfile.TemporaryDirectory() as d:
            for what, data, says in (("no file", None, "No opening book"), ("an empty file", b"", "cannot be read"),
                                     ("half of it", whole[:len(whole) // 2], "cannot be read"), ("a byte short", whole[:-1], "cannot be read"),
                                     ("one bit wrong", whole[:9000] + bytes([whole[9000] ^ 4]) + whole[9001:], "cannot be read"),
                                     ("another file", b"x" * 9000, "cannot be read"), ("too large", whole[:12] + b"\x26\0" + whole[14:] + bytes(9000), "cannot be read")):
                path = os.path.join(d, "book")
                if data is not None:
                    with open(path, "wb") as f:
                        f.write(data)
                out = play(cmd, ["e2e4"], path if data is not None else path + "-none")
                report(says in out and "Willi plays" in out and "(book)" not in out, "book: %s: said, and played without" % what)
            out = play(cmd, ["e2e4"], os.path.join(d, "none"), "-H", "64")
            report(re.search(r"a table of (64|48) KB, no opening book\.", out) is not None and "Willi plays" in out and "(book)" not in out, "book: none and a smaller table: both said")
    out = play(cmd, ["e2e4"], BOOK, "-H", "64")
    report(re.search(r"a table of (64 KB, not (256|128)|48 KB, not 192)\.", out) is not None and "(book)" in out, "book: in use beside a smaller table, which is said")
    out = play(cmd, ["e2e4", "book on"], "off")
    report("(book)" not in out and "No opening book on this disk: Willi plays without." in out, "book: none")


def play(cmd, lines, book="off", *more):
    text = "\n".join(lines + ["quit"]) + "\n"
    r = subprocess.run(cmd + ["play", "-d", "3", "-b", book] + list(more), input=text, capture_output=True, text=True, timeout=3600)
    if r.returncode != 0:
        raise SystemExit("test.py: %s ended with status %d\n%s" % (cmd, r.returncode, r.stderr))
    return r.stdout


class Game:
    """A game at "willi play", a command and its answer at a time. m68k-run reads its input whole before it
    starts, so there each command plays the game anew."""

    def __init__(self, cmd, *args):
        self.cmd, self.lines = cmd + ["play", "-b", "off"] + list(args), []
        self.p = None
        if len(cmd) == 1:
            self.p = subprocess.Popen(self.cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
            self.until()

    def until(self):
        text = b""
        while not text.endswith(b"Your move: ") and b"new game.\n" not in text:
            c = self.p.stdout.read(1)
            if not c:
                break
            text += c
        return text.decode()

    def say(self, line):
        self.lines.append(line)
        if self.p:
            self.p.stdin.write((line + "\n").encode())
            self.p.stdin.flush()
            return self.until()
        r = subprocess.run(self.cmd, input="\n".join(self.lines + ["quit"]) + "\n", capture_output=True, text=True,
                           timeout=3600)
        return r.stdout.replace("new game.\n", "Your move: ").split("Your move: ")[len(self.lines)]

    def close(self):
        if not self.p:
            return 0
        self.p.stdin.write(b"quit\n")
        self.p.stdin.close()
        self.p.stdout.read()
        return self.p.wait()


def longest_share():
    """The most of the level that one move may take with the average on: T_TBX in c/tune.h, its value with the network."""
    with open(os.path.join(HERE, "..", "c", "tune.h"), encoding="utf-8") as f:
        return int(re.search(r"^TUNE2?\(T_TBX, (?:\d+, )?(\d+)\)", f.read(), re.M).group(1)) / 100


STEPS = {"n": [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)], "b": [(1, 1), (1, -1), (-1, 1), (-1, -1)],
         "r": [(1, 0), (-1, 0), (0, 1), (0, -1)]}
STEPS["q"] = STEPS["k"] = STEPS["b"] + STEPS["r"]


def targets(board, at, captures):
    """The squares that the man on `at` reaches; board {(file, rank): letter}; captures: a pawn's two, whatever stands there."""
    man, (x, y) = board[at], at
    kind, white, out = man.lower(), man.isupper(), []
    if kind == "p":
        up = 1 if white else -1
        if captures:
            return [(x - 1, y + up), (x + 1, y + up)]
        if (x, y + up) not in board:
            out.append((x, y + up))
            if y == (1 if white else 6) and (x, y + 2 * up) not in board:
                out.append((x, y + 2 * up))
        return out
    for dx, dy in STEPS[kind]:
        to = (x + dx, y + dy)
        while 0 <= to[0] < 8 and 0 <= to[1] < 8:
            if to not in board or board[to].isupper() != white:
                out.append(to)
            if to in board or kind in "nk":
                break
            to = (to[0] + dx, to[1] + dy)
    return out


def can_move(fen):
    """Has the side to move a legal move? The test's own rules, not the program's. (Castling is never the only one: the rook can step, too.)"""
    rows, side, _, ep = fen.split()[:4]
    board, white = {}, side == "w"
    for y, row in enumerate(rows.split("/")):
        x = 0
        for c in row:
            if c.isalpha():
                board[x, 7 - y] = c
            x += int(c) if c.isdigit() else 1
    passed = (ord(ep[0]) - 97, int(ep[1]) - 1) if ep != "-" else None
    for at in [a for a, m in board.items() if m.isupper() == white]:
        to = targets(board, at, False)
        if board[at] in "Pp":
            to += [t for t in targets(board, at, True) if t == passed or t in board and board[t].isupper() != white]
        for t in to:
            after = dict(board)
            if board[at] in "Pp" and t == passed:
                after.pop((t[0], at[1]), None)
            after[t] = after.pop(at)
            king = [a for a, m in after.items() if m == ("K" if white else "k")][0]
            if not any(king in targets(after, a, True) for a, m in after.items() if m.isupper() != white):
                return True
    return False


def ended(cmd, moves):
    """Is the game over after these moves, typed in for both sides: does the program say so, and is it true by the test's own rules?"""
    out = play(cmd, ["engine none"] + [x for m in moves for x in (m, "position")])
    fens = [l.split("position ", 1)[1] for l in out.split("\n") if "position " in l and "/" in l]
    if "Game over" not in out or len(fens) != len(moves):
        return False
    men = sorted(c for c in fens[-1].split()[0].lower() if c.isalpha() and c != "k")
    seen = [" ".join(f.split()[:4]) for f in [START] + fens]
    return int(fens[-1].split()[4]) >= 100 or men in ([], ["b"], ["n"]) or seen.count(seen[-1]) >= 3 or not can_move(fens[-1])


def ponder_game(cmd, first, replies, depth, unexpected):
    """A game with the option on: its moves, the engine's lines, the position; unexpected(n): reply n is another
    move than the expected one (a king's or rook's pawn's or a knight's step, the first that is legal). whole: it went on to the last
    reply, or to its end by the rules, or no move of the list was legal; a game that stops otherwise is not whole."""
    g, moves, lines = Game(cmd, "-d", str(depth), "-p"), [], []
    others = ("a2a3 h2h3 b1c3 g1f3 a3a4 h3h4 a4a5 h4h5 c3b1 f3g1 e1e2 e1f1 e1d1 e2e1 e2e3 f1g1 g1h1 h1g1 g1f1 d1c1 c1d1 "
              "a1a2 a2a1 a1b1 b1a1 h1h2 h2h1 b2b3 g2g3 b3b4 g3g4 c2c3 d2d3").split()
    whole = False
    out = g.say(first)
    moves.append(first)
    for n in range(replies + 1):
        if "Willi plays " not in out:           # silent, or the player's move has ended the game
            whole = ended(cmd, moves)
            break
        lines.append(out.split("Willi plays ", 1)[1].split(" s)")[0].rsplit(",", 1)[0].replace("\n", " "))
        moves.append(lines[-1].split()[0])
        if n == replies or "Game over" in out:
            whole = n == replies or ended(cmd, moves)
            break
        want = g.say("ponder").split("expects ", 1)[1].split()[0]
        for m in others if unexpected(n) or want == "no" else [want]:
            if unexpected(n) and m == want:
                continue
            out = g.say(m)
            if "not a legal" not in out:
                break
        else:
            whole = True
            break
        moves.append(m)
    fen = g.say("position").split("position ", 1)[1].split("\n")[0]
    g.say("ponder")
    return moves, lines, fen, whole, g.close()


def main(argv):
    if len(argv) not in (2, 3):
        raise SystemExit(__doc__.split("\n\n")[1])
    cmd = [argv[2], "--cpu", "68000", "--ram", "1", argv[1]] if len(argv) == 3 else [argv[1]]
    fails = 0

    def report(ok, what):
        nonlocal fails
        fails += not ok
        print("%s %s" % ("PASS" if ok else "FAIL", what))

    # one run for all cases (a run on the 68000 model starts its tables once)
    script = ["engine none"]
    for fen, move, _ in MOVES:
        script += ["fen " + fen, move, "position"]
    out = play(cmd, script)
    got = [l.split("position ", 1)[1] for l in out.split("\n") if "position " in l and "/" in l]
    refused = out.count("not a legal move here")
    want_refused = sum(1 for _, _, after in MOVES if after is None)
    k = 0
    for fen, move, after in MOVES:
        if after is None:
            # a refused move leaves the position as it was
            ok = got[k] == fen
            report(ok, "refused %s in %s" % (move, fen))
        else:
            ok = got[k] == after
            report(ok, "%s %s in %s -> %s" % ("White" if " w " in fen else "Black", move, fen, got[k]))
        k += 1
    report(refused == want_refused, "illegal moves refused: %d of %d" % (refused, want_refused))

    script = []
    for fen, _ in ENGINE:
        script += ["engine none", "fen " + fen, "go"]
    out = play(cmd, script)
    plays = [l.split("Willi plays ", 1)[1].split()[0] for l in out.split("\n") if "Willi plays " in l]
    for (fen, want), have in zip(ENGINE, plays):
        report(have == want, "engine %s %s in %s" % ("White" if " w " in fen else "Black", have, fen))
    report(len(plays) == len(ENGINE), "engine moves: %d of %d" % (len(plays), len(ENGINE)))

    script = []
    for fen, _ in DEEP:
        script += ["engine none", "fen " + fen, "depth 119", "go"]
    out = play(cmd, script)
    plays = [l.split("Willi plays ", 1)[1].split()[0] for l in out.split("\n") if "Willi plays " in l]
    deep = [l.split("(depth ", 1)[1].split(",")[0] for l in out.split("\n") if "(depth " in l]
    for (fen, want), have, d in zip(DEEP, plays, deep):
        report(have == want, "engine %s %s at depth %s in %s (the stack's floor)" % ("White" if " w " in fen else "Black", have, d, fen))
    report(len(plays) == len(DEEP), "deep searches answered: %d of %d" % (len(plays), len(DEEP)))

    for fen, moves, want in ENDS:
        out = play(cmd, ["engine none", "fen " + fen] + moves.split())
        report("Game over: %s." % want in out, "%s after %s from %s" % (want, moves, fen))

    for what, lines, fen, bottom in BOARD:
        out = board_script(cmd, lines)
        got = [l[9:] for l in out if l.startswith("position ")]
        # the bottom line as it stood at the last "sum" before "position" was typed
        sums = [i for i, l in enumerate(out) if l.startswith("sum ")]
        before = [l[5:] for l in out[:sums[-2]] if l.startswith("line ")][-1]
        report(got == [fen] and (before == bottom or (bottom is None and before.endswith("8/8/_"))), "board: %s -> %s | %s" % (what, got and got[0], before))
        if not lines[-1].startswith("keys fen") and "not a legal" not in (bottom or ""):
            report(out[sums[-2]] == out[sums[-1]], "board: %s: the picture is the one drawn afresh" % what)
    # the engine with White: the board is turned, so the same squares are clicked at other places
    out = board_script(cmd, ["type fen " + MOVES[14][0], click("e7", True), click("e6", True)], "white")
    report(any(l.startswith("line Your move: _") for l in out) and "line Willi is thinking ..." in out and not any("not a legal" in l for l in out),
           "board: a move on the turned board, answered")
    e2e4 = [click("e2"), click("e4")]
    for what, lines, fen in MENUS:
        out = board_script(cmd, e2e4 + lines)
        sums = [l for l in out if l.startswith("sum ")]
        report("position " + fen in out and sums[-2] == sums[-1], "board: the menu: %s; the picture is the one drawn afresh" % what)
    out = board_script(cmd, ["type music on", MENU, "keys !"] + e2e4)
    tune = [l for l in out if l.startswith(("tune ", "sound "))]
    report(tune == ["tune 1", "tune 0", "sound 1"], "board: the tune ends with the menu, a move sounds")
    out = board_script(cmd, ["type sound off"] + e2e4)
    report(not any(l.startswith("sound ") for l in out), "board: no sound when it is switched off")

    # thinking on the player's time: every reply expected, then the same moves with the option off
    model = len(argv) == 3              # shorter games there: see Game
    moves, lines, fen, whole, status = ponder_game(cmd, "e2e4", 6 if model else 20, 4, lambda n: False)
    g = Game(cmd, "-d", "4")
    off = [g.say(m) for m in moves[::2]]
    off = [t.split("Willi plays ", 1)[1].split(" s)")[0].rsplit(",", 1)[0].replace("\n", " ") for t in off if "Willi plays" in t]
    g.close()
    # How long a game lasts is the network's affair: it may be over before the last reply, if that is true by the rules (ended()). But
    # so many answers are compared at the least that it is a test: 11 of 21 here and 5 of 7 on the model, and in the other games 50 of 360 and 5 of 8.
    report(status == 0 and whole and len(lines) >= (5 if model else 11) and lines == off,
           "ponder: %d answers to expected moves, moves and nodes as with the option off" % len(lines))
    changes, ok = 0, True
    for first in ["d2d4"] if model else "e2e4 d2d4 c2c4 g1f3 b2b3 f2f4".split():
        moves, lines, fen, whole, status = ponder_game(cmd, first, 8 if model else 60, 3, lambda n: n % 2 == 1)
        out = play(cmd, ["engine none"] + moves + ["position"])
        ok &= status == 0 and whole and "position " + fen in out and "not a legal" not in out
        changes += len(lines) - 1
    report(ok and changes >= (5 if model else 50), "ponder: %d replies, expected and unexpected in turn, answered" % changes)
    out = board_script(cmd, ["type ponder on", click("e2"), click("e4"), "type ponder", "type ponder off", "keys !"], "black")
    said = [l[5:] for l in out if l.startswith("line Willi")]
    report(any("your time as well" in l for l in said) and any("expects" in l for l in said)
           and any("own time only" in l for l in said), "ponder: the switch on the drawn board")
    sums = [l for l in out if l.startswith("sum ")]
    report(sums[-2] == sums[-1], "ponder: the picture is the one drawn afresh")

    book_cases(cmd, report)
    # the level is a limit: no move of a game over it, from the command to the answer, and none ends far below it
    out = play(cmd, ["book off", "engine none", "time 2", "average off"] + ["go"] * (8 if model else 4) + ["quit"])
    took = [float(t) for t in re.findall(r"(\d+\.\d\d) s\)", out)]
    report(len(took) >= 4 and max(took) <= 2.0 and min(took) > 1.6, "time: %d moves at 2 s, the longest %.2f s" % (len(took), max(took + [0])))
    # with the average on, the rule from the start, one move may take up to T_TBX hundredths of the level, never over 1.14 times the level, and all together no more than the level
    out = play(cmd, ["book off", "engine none", "time 2"] + ["go"] * (8 if model else 6) + ["quit"])
    took = [float(t) for t in re.findall(r"(\d+\.\d\d) s\)", out)]
    report(len(took) >= 6 and max(took) <= min(2.26, 2.0 * longest_share()) and sum(took) <= 2.0 * len(took), "average: %d moves at 2 s, %.2f s on average, the longest %.2f s"
           % (len(took), sum(took) / max(len(took), 1), max(took + [0])))

    print("amiga/test.py: %s" % ("all cases pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
