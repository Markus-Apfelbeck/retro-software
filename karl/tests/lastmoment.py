#!/usr/bin/env python3
"""lastmoment.py BUILD-DIR: with next to no time left, does Karl still see that a move stalemates?

tests/lastmoment.fen has 66 won positions, most of them with several queens, in which a search that ends after its first depth
stalemates: the first depth only values the position after the move. Karl gets each of them with 1, 600 and 650 ms on its
clock for the rest of the game. Its own clock is replaced by one that counts nodes, 120 a millisecond (the pace reckoned for
a Pentium Pro), and that goes in steps of 10 ms as GetTickCount() does under Windows NT, begun just before a step: the
worst case, and the same on every computer. A stalemate counts unless every legal move is one, as on one of the boards.

The fault planted is the one that 2026.1 had: the time looked at after the first depth. It has to be found.

BUILD-DIR has the objects of the program with its assembly; CC32 names the compiler. Our own code, MIT licence."""
import os
import pathlib
import subprocess
import sys

CLOCK = """static int node_clock(struct timeval *t, void *zone)
{
    long ms = (long)((nodes + 1190) / 1200) * 10;
    (void)zone;
    t->tv_sec = ms / 1000;
    t->tv_usec = ms % 1000 * 1000;
    return 0;
}
#define gettimeofday node_clock

"""
WHERE = "static long elapsed_ms(void)\n{"
CURE = "if (depth > 1 && soft_ms && elapsed_ms() >= soft_ms)"
FAULT = "if (soft_ms && elapsed_ms() >= soft_ms)"
FLAGS = ("-m32 -march=pentiumpro -fno-pie -no-pie -O2 -std=c89 -Wno-long-long -D_DEFAULT_SOURCE "
         "-DKARL_ASM -DKARL_NET -Ic -I.").split()
LEFT = 1, 600, 650      # milliseconds


def program(build, name, source):
    """Karl with this source of its search: every other object is the build's."""
    c, exe = build / (name + ".c"), build / name
    c.write_text(source)
    objects = sorted(str(o) for o in build.glob("*.o") if o.name != "search.o")
    subprocess.run([os.environ.get("CC32", "cc"), *FLAGS, "-o", str(exe), str(c), *objects], check=True)
    return exe


class Karl:
    def __init__(self, exe):
        self.p = subprocess.Popen([str(exe)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)

    def ask(self, line, answer):
        self.p.stdin.write(line + "\n")
        for out in self.p.stdout:
            if out.startswith(answer):
                return out.split()
        sys.exit("lastmoment: no answer to " + line)

    def moves(self, position):
        """The legal moves of a position, and whether its side to move stands in check."""
        s = self.ask(position + "\nstate", "state")
        return s[s.index("moves") + 1:], s[s.index("check") + 1] == "1"

    def stalemate(self, position, move):
        return self.moves(position + " moves " + move) == ([], False)


def stalemates(exe, fens, left):
    """The positions, by number, in which Karl stalemates although another move does not."""
    karl, found = Karl(exe), []
    for i, fen in enumerate(fens):
        position = "position fen " + fen
        move = karl.ask("ucinewgame\n%s\ngo wtime %d btime %d" % (position, left, left), "bestmove")[1]
        if karl.stalemate(position, move) and not all(karl.stalemate(position, m) for m in karl.moves(position)[0]):
            found.append(i)
    karl.p.stdin.close()
    karl.p.wait()
    return found


def main():
    build = pathlib.Path(sys.argv[1])
    source = pathlib.Path("c/search.c").read_text()
    for text in WHERE, CURE:
        if source.count(text) != 1:
            sys.exit("lastmoment: not once in c/search.c: " + text)
    source = source.replace(WHERE, CLOCK + WHERE)
    fens = pathlib.Path("tests/lastmoment.fen").read_text().splitlines()
    good, bad = program(build, "moment", source), program(build, "moment-fault", source.replace(CURE, FAULT))
    failed = False
    for left in LEFT:
        n, m = stalemates(good, fens, left), stalemates(bad, fens, left)
        print("%d ms left: %d stalemates in %d won positions, with the planted fault %d" % (left, len(n), len(fens), len(m)))
        for i in n:
            print("  stalemate given:", fens[i])
        failed |= bool(n) or not m
    print("the last moment:", "FAILED" if failed else "no win given away by stalemate, and the planted fault is found")
    return failed


if __name__ == "__main__":
    sys.exit(main())
