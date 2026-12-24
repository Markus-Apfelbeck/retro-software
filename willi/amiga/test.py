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
    ("time, gambits, sound, tune, colours, the board turned twice",
     [MENU, "type }}}}}", "type }", "type }}}", "type }", "type }", "type }", MENU] + rows_down(12), MOVES[2][2]),
    ("the lesson step by step, once back", [MENU, "type }}}}}}}", "keys   ", "keys <", "keys       ", "keys !"], MOVES[2][2]),
    ("two gambits by the cursor and a click on the list", [MENU, "type }}}}}}}}", "type }", "keys             ", "type }", "keys   !", "keys !", "keys !"],
     MOVES[2][2]),
    ("the keys", [MENU, "type }}}}}}}}}}}}}", "keys !", "keys !"], MOVES[2][2]),
]


def board_script(cmd, lines, side="none"):
    """The lines printed by "willi board"; each picture must be the one drawn afresh (command "board")."""
    script = []
    for line in lines:
        script += [line, "sum"]
    script += ["keys !", "type position", "type board", "sum", "type quit"]
    r = subprocess.run(cmd + ["board", "-d", "3", "-c", side], input="\n".join(script) + "\n", capture_output=True,
                       text=True, timeout=3600)
    if r.returncode != 0:
        raise SystemExit("test.py: board ended with status %d\n%s%s" % (r.returncode, r.stdout[-400:], r.stderr))
    return r.stdout.split("\n")


def play(cmd, lines):
    text = "\n".join(lines + ["quit"]) + "\n"
    r = subprocess.run(cmd + ["play", "-d", "3"], input=text, capture_output=True, text=True, timeout=3600)
    if r.returncode != 0:
        raise SystemExit("test.py: %s ended with status %d\n%s" % (cmd, r.returncode, r.stderr))
    return r.stdout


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

    print("amiga/test.py: %s" % ("all cases pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
