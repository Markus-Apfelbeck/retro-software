#!/usr/bin/env python3
"""test_uci: Karl in a UCI dialogue, against another build or the program it started from.

  python3 test_uci.py PROGRAM NAME REFERENCE REFERENCE_NAME [RECORD]
      REFERENCE  the other program, or a file of its answers (.txt) where it cannot run
      RECORD     writes REFERENCE's answers to this file

Both programs get the same lines through a pipe. Their answers must agree line for line, apart from the
name, times and the process number: the same options, iterations, scores, nodes and moves. The positions have castling, en passant,
promotion, mate, stalemate and a long game behind them. PROGRAM must also
  - give NAME as its name, as REFERENCE gives REFERENCE_NAME ("-": the engine's name in version.h);
  - take lines that end in CR LF, as Windows programs send them;
  - keep a time limit;
  - obey while it thinks: answer "isready", end at "stop", give the move of an endless search only when asked, and keep the
    order of lines that were sent ahead of time;
  - play from its opening book and weaker than it can when asked to, and as before when not;
  - end a search at the signal to move now, more than once (SIGUSR1; under Windows Ctrl+Break, win32/signal.h);
  - read games of any length;
  - take a smaller hash table where there is no memory for the one asked for;
  - end with status 0 on "quit" and when its input closes.

Our own code, MIT licence.
"""
import os
import re
import signal
import subprocess
import sys
import threading
import time

SHUFFLE = " ".join(["g1f3 g8f6 f3g1 f6g8"] * 60)      # 240 half-moves
DIALOGUE = [
    "uci",
    "isready",
    "position startpos",
    "go depth 8",
    "position startpos moves e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1",         # White has castled
    "state",
    "go depth 8",
    "position startpos moves e2e4 a7a6 e4e5 d7d5",                                   # exd6 en passant is legal
    "state",
    "go nodes 20000",
    "ucinewgame",
    "position fen 8/P1k5/8/8/8/8/6K1/8 w - - 0 1",                                   # must promote now
    "go depth 9",
    "position fen 7k/5Q2/6K1/8/8/8/8/8 w - - 0 1",                                   # mates next move
    "go depth 6",
    "position fen 7k/5Q2/6K1/8/8/8/8/8 b - - 0 1",                                   # is stalemated
    "state",
    "go depth 6",
    "position startpos moves " + SHUFFLE,
    "state",
    "go depth 6",
    "setoption name HashKB value 64",
    "setoption name Profile value light",
    "position fen r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "go depth 7",
]


def talk(program, lines, end="\n"):
    """The answers to the lines, without what may differ between two runs."""
    r = subprocess.run([program], input="".join(l + end for l in lines), capture_output=True, text=True, timeout=300)
    if r.returncode:
        raise SystemExit("FAIL %s: exit status %d\n%s" % (program, r.returncode, r.stderr))
    out = [l for l in r.stdout.splitlines() if not l.startswith("info string pid")]
    return [re.sub(r" (time|nps) \d+", "", l) for l in out]


def move_now(program):
    """Two searches without a limit in reach, each ended by the signal: the seconds from signal to move, or None."""
    windows = os.name == "nt"
    p = subprocess.Popen([program], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1,
                         creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if windows else 0)
    watchdog = threading.Timer(30, p.kill)
    watchdog.start()
    took = []
    for _ in range(2):
        p.stdin.write("position startpos\ngo depth 100\n")
        while p.stdout.readline().startswith(("id ", "option ")):
            pass                                        # the search has begun when its first line comes
        time.sleep(0.5)
        sent = time.monotonic()
        p.send_signal(signal.CTRL_BREAK_EVENT if windows else signal.SIGUSR1)
        while (line := p.stdout.readline()) and not line.startswith("bestmove "):
            pass
        if not line:
            break
        took.append(time.monotonic() - sent)
    p.stdin.close()
    p.wait()
    watchdog.cancel()
    return max(took) if len(took) == 2 and p.returncode == 0 else None


def without_new_switches(want, got):
    """The reference's lines without the switches that only it has and that are off unless they are asked for. Willi goes on
    from where Karl started and gets new ones; off, they change no search, and the searches here are compared line by line.
    A new switch that is on, or a new option of another kind, stays a fault."""
    off = re.compile(r"option name .* type check default false$")
    return [l for l in want if l in got or not off.match(l)]

def long_games(program):
    """Games longer than the board's history (1,024 half-moves) and than a line of 8 KB: Karl has to answer as after the pawn moves
    alone and what followed the last of them.
    Up to 2026.1 he stopped reading after 888 half-moves and thought about the position there. A list of faults."""
    faults = []
    rest = ["g1f3", "g8f6", "f3g1", "f6g8"]
    for length in (880, 886, 889, 1201, 3003, 10007):
        moves = []
        for f in "abcdegh":                         # a pawn move of each side, then the king's knights go back and forth
            moves += ["%s2%s3" % (f, f), "%s7%s6" % (f, f)] + rest * (length // 28 - 1)
        moves += (rest * 20)[:length - len(moves)]
        last = moves.index("h7h6") + 1
        short = "position startpos moves " + " ".join([m for m in moves[:last] if m not in rest] + moves[last:])
        ask = ["state", "go depth 7", "quit"]
        long_way, short_way = talk(program, ["position startpos moves " + " ".join(moves)] + ask), talk(program, [short] + ask)
        if length - last > 200:                     # of a longer row without a pawn move Karl may keep the end alone: repetitions are not all counted
            long_way[0], short_way[0] = (re.sub(r" reps \d+", "", w[0]) for w in (long_way, short_way))
        if len(moves) != length or long_way != short_way or " fifty %d " % (length - last) not in long_way[0] or not long_way[-1].startswith("bestmove "):
            faults.append("%d half-moves: %s, not %s" % (len(moves), long_way[-1:], short_way[-1:]))
    return faults


def small_memory(program):
    """A hash table larger than the memory: Karl has to take a smaller one, say so and play (it crashed up to 2026.1). None where memory cannot be limited."""
    try:
        import resource
    except ImportError:
        return None
    r = subprocess.run([program], input="setoption name Hash value 256\nposition startpos\ngo depth 6\nquit\n", capture_output=True, text=True, timeout=60,
                       preexec_fn=lambda: resource.setrlimit(resource.RLIMIT_AS, (60 << 20, 60 << 20)))
    return r.returncode == 0 and "info string not enough memory: the hash table has " in r.stdout and "bestmove " in r.stdout


# and those that Karl alone has
KARLS = ("option name OwnBook ", "option name Skill ", "option name Chance ")
SKILLS = 8


def book_and_skill(program):
    """The opening book and the weaker opponents: a list of faults."""
    faults = []

    def check(what, good):
        if not good:
            faults.append(what)

    def moves(setting, position, go="go depth 4"):
        """Forty answers with forty different chances, each as (how it came about, move)."""
        lines = setting + [l for i in range(40) for l in ("setoption name Chance value %d" % (i + 1), position, go)]
        out, how = [], "search"
        for l in talk(program, lines + ["quit"]):
            if l in ("info string book", "info string skill"):
                how = l.split()[2]
            elif l.startswith("bestmove "):
                out.append((how, l.split()[1]))
                how = "search"
        return out

    start, mate = "position startpos", "position fen 7k/5Q2/6K1/8/8/8/8/8 w - - 0 1"
    book, weak = ["setoption name OwnBook value true"], "setoption name Skill value %d"
    first = moves(book, start)
    check("the book's first moves: %s" % sorted(set(first)), {h for h, _ in first} == {"book"} and 2 <= len(set(first)) <= 20)
    check("the same chance, another move", first == moves(book, start))
    check("a book for a position with six men", {h for h, _ in moves(book, mate)} == {"search"})
    check("without the options a book or a skill", {h for h, _ in moves([], start)} == {"search"})
    for s in range(1, SKILLS + 1):
        check("skill %d misses mate in one" % s, all(h == "skill" and m in ("f7f8", "f7g7", "f7h7", "f7e8") for h, m in moves([weak % s], mate)))
    check("the weaker half plays from the book", {h for h, _ in moves(book + [weak % (SKILLS // 2)], start)} == {"skill"})
    check("the stronger half does not", {h for h, _ in moves(book + [weak % SKILLS], start)} == {"book"})
    check("the weakest plays few different moves", len(set(moves([weak % 1], start))) >= 8)
    return faults


def orders(program):
    """What the program does with lines that come while it thinks: a list of faults."""
    faults = []

    def play(what, steps, want, longest):
        """steps: (line, seconds to wait after it); want: the answers without the search's own lines."""
        p = subprocess.Popen([program], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        watchdog = threading.Timer(30, p.kill)
        watchdog.start()
        began = time.monotonic()
        for line, wait in steps:
            p.stdin.write(line + "\n")
            p.stdin.flush()
            time.sleep(wait)
        p.stdin.close()
        out = [l.split()[0] for l in p.stdout.read().splitlines() if not l.startswith("info ")]
        p.wait()
        watchdog.cancel()
        took = time.monotonic() - began - sum(w for _, w in steps)
        if out != want or p.returncode or took > longest:
            faults.append("%s: %s, status %s, %.2f s" % (what, out, p.returncode, took))

    mate = "position fen 7k/5Q2/6K1/8/8/8/8/8 w - - 0 1"
    play("stop", [("position startpos", 0), ("go infinite", 0.5), ("isready", 0.3), ("stop", 0.3), ("go depth 2", 0)],
         ["readyok", "bestmove", "bestmove"], 1)
    play("stop at once", [("position startpos", 0), ("go infinite", 0), ("stop", 0)], ["bestmove"], 1)
    play("stop with a depth", [("position startpos", 0), ("go depth 100", 0.3), ("stop", 0)], ["bestmove"], 1)
    play("an endless search that is at its end", [(mate, 0), ("go infinite", 1), ("isready", 0.3), ("stop", 0)],
         ["readyok", "bestmove"], 1)
    play("quit", [("position startpos", 0), ("go infinite", 0.3), ("quit", 0)], ["bestmove"], 1)
    play("the end of the input", [("position startpos", 0), ("go infinite", 0.3)], ["bestmove"], 1)
    play("lines ahead of time", [("position startpos", 0), ("go depth 6", 0), (mate, 0), ("isready", 0), ("go depth 3", 0)],
         ["bestmove", "readyok", "bestmove"], 5)
    return faults


def main():
    if len(sys.argv) not in (5, 6):
        raise SystemExit(__doc__)
    program, name, reference, reference_name = sys.argv[1:5]
    if "-" in (name, reference_name):
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import version
        now = version.words()["ENGINE"]
    name, reference_name = (now if n == "-" else n for n in (name, reference_name))
    fails = 0

    def report(ok, what):
        nonlocal fails
        print("%s %s" % ("PASS" if ok else "FAIL", what))
        fails += not ok

    if reference.endswith(".txt"):
        with open(reference) as f:
            want = f.read().splitlines()
    else:
        want = talk(reference, DIALOGUE + ["quit"])
    got = talk(program, DIALOGUE + ["quit"])
    if reference_name != name:
        want = without_new_switches(want, got)
    if len(sys.argv) == 6:
        with open(sys.argv[5], "w") as f:
            f.write("\n".join(want) + "\n")
    if reference_name != name:
        got = [l for l in got if not l.startswith(KARLS)]
    names = (got.pop(0), want.pop(0))
    report(names == ("id name " + name, "id name " + reference_name), "the names: %s, %s" % names)
    for w, g in zip(want, got):
        if w != g:
            print("  want %s\n  got  %s" % (w, g))
            break
    report(got == want, "the dialogue: %d lines, %d searches" % (len(want), sum(l.startswith("bestmove") for l in want)))
    moves = [l.split()[1] for l in got if l.startswith("bestmove")]
    report(len(moves) == sum(l.startswith("go") for l in DIALOGUE) and moves[3] == "a7a8q" and moves[5] == "0000",
           "a move for every search: %s" % " ".join(moves))
    plain = [l for l in talk(program, DIALOGUE + ["quit"], "\r\n")[1:] if reference_name == name or not l.startswith(KARLS)]
    report(plain == want, "lines that end in CR LF")
    plain = [l for l in talk(program, DIALOGUE)[1:] if reference_name == name or not l.startswith(KARLS)]
    report(plain == want, "the end of the input ends the program")

    began = time.monotonic()
    timed = talk(program, ["position startpos", "go movetime 1000", "quit"])
    took = time.monotonic() - began
    report(timed[-1].startswith("bestmove ") and 0.4 < took < 2.0, "one second for a move: %.2f s" % took)

    faults = long_games(program)
    report(not faults, "games of up to 10,000 half-moves%s" % "".join("\n  " + f for f in faults))

    small = small_memory(program)
    if small is not None:
        report(small, "a hash table larger than the memory")

    faults = book_and_skill(program)
    report(not faults, "the opening book and %d weaker opponents%s" % (SKILLS, "".join("\n  " + f for f in faults)))

    faults = orders(program)
    report(not faults, "orders while it thinks%s" % "".join("\n  " + f for f in faults))

    took = move_now(program)
    report(took is not None and took < 1.0, "the signal to move now: %s" % ("no move" if took is None else "%.2f s" % took))

    print("%s: the UCI dialogue, %s" % (program, "all checks pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
