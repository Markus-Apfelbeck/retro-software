"""endings: Willi plays pawn endings against a king alone to mate.

  python3 tests/endings.py PROGRAM [NAME=VALUE ...]

The program plays each position against itself, 4,590 nodes a move, about what an Amiga 500 searches in 15 s, once with White
and once with the colours exchanged as the stronger side, which must mate before the fifty-move rule makes it a draw. These six
were the draws among 1,438 such endings without the option BarePawns (c/net.c, bare_pawns()): the promotion was
put off. The bench positions do not see the option, so this is its test. The draws need a build that sees the node limit at
every node (-DWILLI_POLL=1), as in the games in which they were found.

Our own code, MIT licence.
"""
import subprocess
import sys

NODES = 4590
WON = """
8/4P3/8/8/K7/8/2k5/8
8/4P1K1/8/8/8/3k4/8/8
8/1P6/5K2/8/8/8/8/4k3
8/4P3/8/8/8/8/8/1k1K4
8/6P1/k7/8/6K1/8/8/8
8/K6P/8/8/8/8/2k5/8
""".split()


def exchanged(board):
    return "/".join(rank.swapcase() for rank in reversed(board.split("/")))


def square_of_pawn(board, pawn):
    for r, rank in enumerate(board.split("/")):
        f = 0
        for c in rank:
            if c == pawn:
                return "abcdefgh"[f] + str(8 - r)
            f += int(c) if c.isdigit() else 1
    return None


def play(engine, board, side):
    """None if the stronger side, which begins, mates in time; else what happened."""
    def ask(line):
        print(line, file=engine.stdin, flush=True)
    fen = "%s %s - - 0 1" % (board, side)
    pawn = square_of_pawn(board, "P" if side == "w" else "p")
    moves, quiet, score = [], 0, ""
    ask("ucinewgame")
    while quiet < 100:
        ask("position fen " + fen + (" moves " + " ".join(moves) if moves else ""))
        ask("go nodes %d" % NODES)
        stronger = len(moves) % 2 == 0
        for line in engine.stdout:
            word = line.split()
            if stronger and "score" in word:
                score = " ".join(word[word.index("score") + 1:][:2])
            if word and word[0] == "bestmove":
                break
        else:
            return "the program ended"
        move = word[1]
        if move == "0000":              # mate or stalemate: the last score of the stronger side tells
            return None if not stronger and score == "mate 1" else "no move after %d half-moves, score %s" % (len(moves), score)
        quiet += 1
        if stronger and move[:2] == pawn:
            quiet, pawn = 0, None if len(move) == 5 else move[2:4]
        moves.append(move)
    return "a draw by the fifty-move rule after %d half-moves" % len(moves)


def main():
    engine = subprocess.Popen([sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    for option in sys.argv[2:]:
        print("setoption name %s value %s" % tuple(option.split("=")), file=engine.stdin, flush=True)
    bad = 0
    for board in WON:
        for b, side in ((board, "w"), (exchanged(board), "b")):
            fault = play(engine, b, side)
            if fault:
                bad += 1
                print("%s %s: %s" % (b, side, fault))
    engine.communicate("quit\n")
    print("endings: %d of %d won endings against a king alone are won" % (2 * len(WON) - bad, 2 * len(WON)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
