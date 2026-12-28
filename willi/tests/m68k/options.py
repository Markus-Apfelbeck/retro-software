#!/usr/bin/env python3
"""options: what the A500 program switches on, read from amiga/a500.c, for every test that plays with its engine.

run.py's build() and integrity.py write a500_options.h beside a program's objects; the test calls a500_options(1) to set them, and
a500_options(0) at its end says how many are no longer so. uci_options() has the same by their UCI names (uci/uci.c), for the host program.

  python3 tests/m68k/options.py       every test of this directory takes them from here, or the exit status is 1

Until 27 December 2026 each test had its own list, and three of them lacked BarePawns. Our own code, MIT licence.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(os.path.dirname(HERE))
OWN = {"evaltest.c": "it goes through both states of the options itself", "loadtest.c": "no search", "libc.c": "no test", "uci68k.c": "options by UCI"}


def a500(willi=WILLI):
    """The variables that a500.c sets to 1 between search_init() and eval_use_tuned(1); anything else there is an error."""
    with open(os.path.join(willi, "amiga", "a500.c")) as f:
        text = re.sub(r"/\*.*?\*/", "", f.read(), flags=re.S)
    block = text.split("    search_init();\n")[1].split("eval_use_tuned(1);")[0]
    names = []
    for s in (x.strip() for x in block.split(";")):
        if not s:
            continue
        if not re.fullmatch(r"((search_options\.|eval_)\w+ = )+1", s):
            raise SystemExit("options.py: not understood in amiga/a500.c: " + s)
        names += s.split(" = ")[:-1]
    if "eval_net" not in names or len(names) < 7:
        raise SystemExit("options.py: the options of amiga/a500.c were not found")
    return names


def write(where, willi=WILLI):
    with open(os.path.join(where, "a500_options.h"), "w") as f:
        f.write("/* What amiga/a500.c switches on; written by tests/m68k/options.py. set: do it; else: how many are not on\n"
                " * (eval_net is -1 after a search that needed no network, c/net.c net_prepare()). */\n"
                "static int a500_options(int set)\n{\n    int off = 0;\n")
        for n in a500(willi):
            f.write("    if (set)\n        %s = 1;\n    off += %s == 0;\n" % (n, n))
        f.write("    return off;\n}\n")


def uci_options(willi=WILLI):
    with open(os.path.join(willi, "uci", "uci.c")) as f:
        table = {v: k for k, v in re.findall(r'\{ "(\w+)", &(\w+(?:\.\w+)?) \}', f.read())}
    return [table[n] + "=true" for n in a500(willi)]


def table():
    """The A500 program's transposition table: 256 KB, or, beside the second table of a network with 96 sums a view (c/net.c), 192 KB with entries
    of 12 bytes: as many of them, and in the tests, whose positions are searched once, the same tree. (More than eight searches after each other are not
    the same for certain: such an entry knows its age modulo 8, the other one modulo 64.)"""
    with open(os.path.join(WILLI, "c", "net_weights.h")) as f:
        return ["-DWILLI_TT_KB=192", "-DWILLI_TT12=1"] if "#define NET_H 96\n" in f.read() else ["-DWILLI_TT_KB=256"]


def main():
    bad = 0
    for name in sorted(os.listdir(HERE)):
        if not name.endswith(".c") or name in OWN:
            continue
        with open(os.path.join(HERE, name)) as f:
            text = f.read()
        if "a500_options(1)" not in text or "a500_options(0)" not in text or re.search(r"(search_options\.\w+|eval_(net|bare_pawns|second_fit)) = ", text):
            bad += 1
            print("options: %s has options of its own" % name)
    print("options: %s of amiga/a500.c%s" % (", ".join(uci_options()), "" if bad else ", the same in every test"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
