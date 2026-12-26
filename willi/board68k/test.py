#!/usr/bin/env python3
"""test: CalcSim Chess with the drawn board of 640 x 480: every kind of move in both colours and every end of a game.

  python3 board68k/test.py PROGRAM [RUNNER CPU]

PROGRAM is the front end built for a host (cc ... board68k/game.c c/*.c) or, with RUNNER (tools/m68k-run)
and its processor, the chess-m68k.elf of a machine's build.py: the same C as that machine's program, with its
routines. Each case types its commands at "chess play" as the console would
and reads what the program prints:

  moves   from a position, with the engine playing neither side, the player's move and the
          position after it (FEN): quiet, capture, single and double step, en passant, both
          castlings, the four promotions and two capturing promotions, for White and for Black;
          an illegal castling (through an attacked square) and an impossible move refused
  engine  the engine's own move of a kind, where it is the only move or the clear one: en passant
          for each colour (the only legal move), a promotion for each colour
  ends    checkmate for each colour, stalemate, threefold repetition, the fifty-move rule and
          insufficient material, each announced with its result
  board   the drawn board ("chess board" on screen_script.c's picture in memory): moves by clicks for
          both sides, the board turned when the engine has White, a promotion's choice by click, by
          key and given up, a refused move, the end of a game, a new game by its button, moves typed
          with a correction; and after every one of them the picture, drawn square by square as it
          changed, is the picture drawn afresh

Our own code, MIT licence.
"""
import subprocess
import sys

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


NEW_GAME, QUIT, LEVEL = "click 500 340", "click 590 340", "click 550 375"


def click(square, flip=False):
    """The script's line for a click in the middle of a square (view.c's layout)."""
    column, row = ord(square[0]) - 97, 8 - int(square[1])
    if flip:
        column, row = 7 - column, 7 - row
    return "click %d %d" % (24 + 54 * column + 27, 6 + 54 * row + 27)


# (what, the script, the position it ends in, the bottom line at the end)
BOARD = [
    ("a capture by two clicks",
     ["type fen k7/8/8/8/8/6r1/7P/7K w - - 0 1", click("h2"), click("g3")],
     "k7/8/8/8/8/6P1/8/7K b - - 0 1", "Black to move. Your move: _"),
    ("another piece chosen, then a capture", ["type fen " + MOVES[3][0], click("g1"), click("e4"), click("d5")],
     MOVES[3][2], "Black to move. Your move: _"),
    ("a piece put back by a second click", [click("g1"), click("g1"), click("f3")], START, "White to move. Your move: _"),
    ("Black's move", ["type fen " + MOVES[14][0], click("e7"), click("e6")], MOVES[14][2],
     "White to move. Your move: _"),
    ("castling: the king's two squares", ["type fen " + CASTLE % "w", click("e1"), click("g1")],
     "r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R4RK1 b kq - 1 1", "Black to move. Your move: _"),
    ("an illegal move refused", [click("e2"), click("e5")], START, "e2e5: not a legal move here"),
    ("a promotion, the rook clicked", ["type fen " + PROMO_W, click("a7"), click("a8"), click("d5")],
     "Rn2k3/8/8/8/8/8/8/4K3 b - - 0 1", "Black to move. Your move: _"),
    ("a promotion, n typed", ["type fen " + PROMO_W, click("a7"), click("b8"), "keys N"],
     "1N2k3/8/8/8/8/8/8/4K3 b - - 0 1", "1/2-1/2, insufficient material."),
    ("a promotion of Black's, the queen clicked", ["type fen " + PROMO_B, click("a2"), click("b1"), click("c5")],
     "4k3/8/8/8/8/8/8/1q2K3 w - - 0 2", "White to move. Your move: _"),
    ("a promotion given up", ["type fen " + PROMO_W, click("a7"), click("a8"), click("h1")], PROMO_W,
     "White to move. Your move: _"),
    ("typed, with Backspace and Esc", ["keys d2!", "type e2e<<e2<<2e4"], MOVES[2][2], "Black to move. Your move: _"),
    ("typed right after a click on an empty square", [click("e5"), "type e2e4"], MOVES[2][2],
     "Black to move. Your move: _"),
    ("typed right after a click on a piece", [click("g1"), "type e2e4"], MOVES[2][2], "Black to move. Your move: _"),
    ("a click that chooses nothing in the middle of a typed move", ["keys e2", click("e5"), "type e4"], MOVES[2][2],
     "Black to move. Your move: _"),
    ("typed in capitals", ["type DEPTH 3", "type FEN " + START, "type E2E4"], MOVES[2][2],
     "Black to move. Your move: _"),
    ("the end of a game", ["type " + m for m in "f2f3 e7e5 g2g4 d8h4".split()],
     "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3", "0-1, checkmate."),
    ("no move after the end", ["type " + m for m in "f2f3 e7e5 g2g4 d8h4".split()] + [click("a2"), click("a3")],
     "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3", "0-1, checkmate."),
    ("a long line shows its end", ["keys fen " + "8/" * 45], START, ("fen " + "8/" * 45)[-74:] + "_"),
]


def board_script(cmd, lines, side="none"):
    """The lines printed by "chess board"; each picture must be the one drawn afresh (command "board")."""
    script = []
    for line in lines:
        script += [line, "sum"]
    script += ["keys !", "type position", "type board", "sum", "type quit"]
    r = subprocess.run(cmd + ["board", "-d", "3", "-c", side], input="\n".join(script) + "\n", capture_output=True,
                       text=True, timeout=3600)
    if r.returncode != 0:
        raise SystemExit("test.py: board ended with status %d\n%s%s" % (r.returncode, r.stdout[-400:], r.stderr))
    return r.stdout.split("\n")


def positions(out):
    """The answers to "position" on the bottom line (a line being typed ends in "_")."""
    return [l[5:] for l in out if l.startswith("line ") and l.count("/") == 7 and l[-1] != "_"]


def play(cmd, lines):
    text = "\n".join(lines + ["quit"]) + "\n"
    r = subprocess.run(cmd + ["play", "-d", "3"], input=text, capture_output=True, text=True, timeout=3600)
    if r.returncode != 0:
        raise SystemExit("test.py: %s ended with status %d\n%s" % (cmd, r.returncode, r.stderr))
    return r.stdout


def main(argv):
    if len(argv) not in (2, 4):
        raise SystemExit(__doc__.split("\n\n")[1])
    cmd = [argv[2], "--cpu", argv[3], "--ram", "1", argv[1]] if len(argv) == 4 else [argv[1]]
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
        got = positions(out)
        # the bottom line as it stood at the last "sum" before "position" was typed
        sums = [i for i, l in enumerate(out) if l.startswith("sum ")]
        before = [l[5:] for l in out[:sums[-2]] if l.startswith("line ")][-1]
        report(got == [fen] and before == bottom, "board: %s -> %s | %s" % (what, got and got[0], before))
        if not lines[-1].startswith("keys fen") and "not a legal" not in bottom:
            report(out[sums[-2]] == out[sums[-1]], "board: %s: the picture is the one drawn afresh" % what)
    # the engine with White: the board is turned, so the same squares are clicked at other places
    out = board_script(cmd, ["type fen " + MOVES[14][0], click("e7", True), click("e6", True)], "white")
    report(any(l.startswith("line Willi plays ") for l in out) and not any("not a legal" in l for l in out),
           "board: a move on the turned board, answered")
    out = board_script(cmd, [click("e2"), click("e4"), NEW_GAME])
    asked = "line Click again for a new game." in out
    out = board_script(cmd, [click("e2"), click("e4"), NEW_GAME, NEW_GAME])
    report(asked and START in positions(out), "board: a new game, asked once more in a running one")
    out = board_script(cmd, ["type f2f3", "type e7e5", "type g2g4", "type d8h4", NEW_GAME])
    report(START in positions(out), "board: a new game at once after the end")

    for moves, clicks in ([], 1), (["type e2e4"], 2):
        r = subprocess.run(cmd + ["board", "-d", "3", "-c", "none"], input="\n".join(moves + [QUIT] * clicks) + "\ntype d2d4\n",
                           capture_output=True, text=True, timeout=3600)
        report(r.returncode == 0 and "d2d4" not in r.stdout and
               ("line Click again to leave the game." in r.stdout) == (clicks == 2), "board: left by its button, clicked %d" % clicks)

    small, capitals = (subprocess.run(cmd + args, input="%s\n%s\n" % typed, capture_output=True, text=True,
                                      timeout=3600).stdout
                       for args, typed in ((["play", "-d", "2", "-c", "white"], ("e7e5", "quit")),
                                           (["PLAY", "-D", "2", "-C", "WHITE"], ("E7E5", "QUIT"))))
    cut = lambda t: [line.split(" nodes")[0] for line in t.split("\n")]  # the seconds behind differ
    report("Willi plays" in small and cut(small) == cut(capitals), "the arguments and commands in capitals")

    texts = subprocess.run(cmd + ["board", "-t", "8", "-c", "none"], input="\n".join([LEVEL] * 5 + ["type depth 4", LEVEL, "type quit"]) + "\n",
                           capture_output=True, text=True, timeout=3600).stdout.split("\n")
    levels = [t[6:] for t in texts if t.startswith("level ")]
    want = ["%d s a move" % t for t in (8, 15, 30, 60, 180, 5)] + ["Depth 4", "5 s a move"]
    report(levels == want, "board: the time a move by its button: %s" % ", ".join(levels))

    print("board68k/test.py: %s" % ("all cases pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
