#!/usr/bin/env python3
"""talk: a front end's side of the conversation in dialogue.txt, with the engine on this machine (model.c, -DHEADLESS_HOST).

  python3 headless/talk.py [--out DIR] [--lines]      --lines: only print what is said, one line each, for a partner elsewhere

Every answer has to come in 20 seconds, in its order, every "bestmove" has to belong to a "go", and after "quit" the program has to end with status 0.
Our own code, MIT licence.
"""
import argparse
import os
import queue
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)


def long_game():
    """300 moves of both sides: the knights out and home, now and then a pawn, so that the fifty moves start anew."""
    moves, pawns = [], [a + b for a, b in zip(["b2b3 ", "c2c3 ", "d2d3 ", "e2e3 ", "g2g3 "], ["b7b6", "c7c6", "d7d6", "e7e6", "g7g6"])]
    while len(moves) < 300:
        for pair in ("g1f3 g8f6", "f3g1 f6g8", "b1a3 b8a6", "a3b1 a6b8") * 6 + ((pawns.pop(0),) if pawns else ()):
            moves += pair.split()
    return "position startpos moves " + " ".join(moves[:300])


def script():
    with open(os.path.join(HERE, "dialogue.txt")) as f:
        for line in f:
            line = line.rstrip("\n")
            if line == "@long":
                line = "> " + long_game()
            if line and line[0] != "#":
                yield line[0], line[2:]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=os.path.join(os.path.dirname(HERE), "build-headless"))
    ap.add_argument("--lines", action="store_true")
    a = ap.parse_args()
    if a.lines:
        for kind, text in script():
            print(kind + " " + text)
        return 0
    import test
    p = subprocess.Popen([test.host(os.path.abspath(a.out), "000", hears=True)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
    heard = queue.Queue()

    def listen():
        for line in p.stdout:
            heard.put(line.rstrip("\n"))
        heard.put(None)
    threading.Thread(target=listen, daemon=True).start()
    asked = answered = said = 0
    for kind, text in script():
        if kind == ">":
            asked += text.split(" ")[0] == "go"
            said += 1
            p.stdin.write(text + "\n")
            p.stdin.flush()
        elif kind == "~":
            time.sleep(int(text) / 1000)
        else:
            while True:
                try:
                    line = heard.get(timeout=20)
                except queue.Empty:
                    raise SystemExit("talk.py: no \"%s\" in 20 seconds" % text)
                if line is None:
                    raise SystemExit("talk.py: the engine ended before \"%s\"" % text)
                answered += line.startswith("bestmove")
                if line.startswith(text):
                    break
                if line.split(" ")[0] == text.split(" ")[0] and not line.startswith(("id", "info")):
                    raise SystemExit("talk.py: \"%s\" instead of \"%s\"" % (line, text))
    status = p.wait(timeout=20)
    while (line := heard.get(timeout=5)) is not None:
        answered += line.startswith("bestmove")
    if status or asked != answered:
        raise SystemExit("talk.py: status %d, %d times go, %d answers" % (status, asked, answered))
    print("headless talk: %d lines said, every answer in its order, %d searches, status 0" % (said, asked))
    return 0


if __name__ == "__main__":
    sys.exit(main())
