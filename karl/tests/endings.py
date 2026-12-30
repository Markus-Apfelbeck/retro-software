"""endings: Karl plays won endings against a bare king to the end.

  python3 tests/endings.py PROGRAM

Each position is played by the program against itself with NODES nodes a move, and White must give mate before the
fifty-move rule makes it a draw. Before net/net.c judged such positions by a rule of its own, the first two were drawn: the queen
was there, but White's king wandered about at a distance, and the search did not see far enough to call it back.
The program says "bestmove 0000" where there is no legal move; whether that is mate or stalemate, White's last score tells.

Our own code, MIT licence.
"""
import subprocess
import sys

NODES = 30000
WON = [
    "4K3/P7/8/8/8/8/2k5/8 w - - 0 1",
    "8/2P3K1/k7/8/8/8/8/8 w - - 0 1",
    "8/P6k/8/8/8/8/8/K7 w - - 0 1",             # it promoted after nine moves
    "8/P6k/8/8/8/8/6K1/8 w - - 0 1",            # and here not before depth 16
    "8/8/4k3/8/4K3/4P3/8/8 b - - 0 1",          # the pawn needs its king, who has the opposition
    "7K/8/8/3k4/8/8/8/Q7 w - - 0 1",
    "7K/8/8/3k4/8/8/8/R7 w - - 0 1",
    "7K/8/8/3k4/8/8/8/BB6 w - - 0 1",
    "7K/8/8/3k4/8/8/8/BN6 w - - 0 1",             # only a1 and h8 will do
    "7K/8/8/3k4/8/8/8/1BN5 w - - 0 1",            # and here a8 and h1
]


def play(engine, fen):
    """None if White mates in time, else what happened."""
    moves, quiet, score = [], 0, ""
    ask = lambda line: print(line, file=engine.stdin, flush=True)
    ask("ucinewgame")
    while quiet < 100:
        ask("position fen %s moves %s" % (fen, " ".join(moves)) if moves else "position fen " + fen)
        ask("go nodes %d" % NODES)
        white = (fen.split()[1] == "w") == (len(moves) % 2 == 0)
        for line in engine.stdout:
            word = line.split()
            if white and "score" in word:
                score = " ".join(word[word.index("score") + 1:][:2])
            if word and word[0] == "bestmove":
                break
        else:
            return "the program ended"
        if word[1] == "0000":
            return None if not white and score == "mate 1" else "no move left after %d half-moves, White's score %s" % (len(moves), score)
        pawn = "P" in fen and not any(len(m) == 5 for m in moves) and white and moved_pawn(fen, moves, word[1])
        quiet = 0 if pawn else quiet + 1
        moves.append(word[1])
    return "a draw by the fifty-move rule after %d half-moves" % len(moves)


def moved_pawn(fen, moves, move):
    """Whether White's only pawn makes this move."""
    for r, rank in enumerate(fen.split()[0].split("/")):
        f = 0
        for c in rank:
            if c == "P":
                square = "abcdefgh"[f] + str(8 - r)
            f += int(c) if c.isdigit() else 1
    for m in moves:
        if m[:2] == square:
            square = m[2:4]
    return move[:2] == square


engine = subprocess.Popen([sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
bad = 0
for fen in WON:
    fault = play(engine, fen)
    bad += fault is not None
    print("%s: %s" % (fen, fault or "won"))
engine.communicate("quit\n")
if bad:
    sys.exit("%s: %d of %d won endings are not won" % (sys.argv[1], bad, len(WON)))
print("%s: %d endings against a bare king, all won" % (sys.argv[1], len(WON)))
