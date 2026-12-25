#!/usr/bin/env python3
"""version.py WORD: a word of version.h (NAME, EDITION, VERSION, PLAYER, SEARCH, ENGINE) for the scripts. Our own code, MIT licence."""
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent


def words():
    w = dict(re.findall(r'^#define (\w+) "([^"]+)"', (HERE / "version.h").read_text(), re.M))
    w["ENGINE"] = "%s NN%s" % (w["SEARCH"], re.search(r"^#define NET_H (\d+)", (HERE / "net/weights.h").read_text(), re.M).group(1))
    return w


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in words():
        raise SystemExit(__doc__)
    print(words()[sys.argv[1]])
