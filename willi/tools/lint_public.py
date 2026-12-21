#!/usr/bin/env python3
"""lint_public: keep development references out of Willi's public text.

Willi is developed in the open. Its sources, comments and documents describe the engine and the
measurements behind it, and they say so without the bookkeeping of the development process:
no step or experiment ids, no issue or pull-request numbers, no names of work streams, no
pointers into development logs. A measurement is cited by what was measured, on which machine,
and when. This check fails on the patterns that such references take.

  python3 tools/lint_public.py [ROOT]     (ROOT defaults to the willi/ folder of this script)
  python3 tools/lint_public.py --self-test   (each pattern must catch its sample, and the
                                              assembler immediates must pass)

Exit status 0 when clean; otherwise every offending line is printed as FILE:LINE: TEXT.

Our own code, MIT licence.
"""
import os
import re
import sys

TEXT = (".c", ".h", ".s", ".py", ".sh", ".md", ".json", ".txt", ".epd", ".fen", ".rs", ".toml", ".ld", "Makefile",
        "LICENSE", "NOTICE", "PROVENANCE")
PATTERNS = [
    (re.compile(r"(?<!\(A0,)\bS\d{1,2}[a-h]?(?:-[a-h])?\b"), "a step id"),      # T(A0,S1) is ReGIS: text size 1
    (re.compile(r"(?<!-)\b[A-Z]{1,2}-\d{2,3}\b"), "an experiment or decision id"),   # not the end of DEC's EK-VT3XX-GP-002
    (re.compile(r"\bU\d\d\b|\bpk\d\d\b"), "a study id"),
    (re.compile(r"(?<![0-9A-Za-z&])#\d{3,5}\b(?!,)"), "an issue or pull-request number"),
    (re.compile(r"\bprofile A\d\b"), "a profile id"),
    (re.compile(r"\b(lane|lanes|coordinator|operator|private|internal)\b", re.I), "a word kept out of public text"),
    (re.compile(r"CHESS-DIAB|CHESSMSX|ENGINEERING-LOG|PLAN\.md|evidence/|\brun id\b|\bsession\b", re.I),
     "a development reference"),
    (re.compile(r"CHESS040"), "the history name outside docs/HISTORY.md and PROVENANCE"),
]
# The history name belongs to the record of how the engine came about, and only there.
HISTORY_NAME_OK = {os.path.join("docs", "HISTORY.md"), "PROVENANCE", "CHANGELOG.md"}


def text_files(root):
    for d, dirs, files in os.walk(root):
        dirs[:] = sorted(x for x in dirs if not x.startswith((".", "build", "__pycache__", "target")))
        for f in sorted(files):
            if f.endswith(TEXT) or f in TEXT:
                yield os.path.join(d, f)


def scan(path, rel):
    bad = []
    is_asm = path.endswith(".s")
    for n, line in enumerate(open(path, encoding="utf-8"), 1):
        # In assembly only the comment (after "|") is text: "#127" there is an immediate.
        text = line.split("|", 1)[1] if is_asm and "|" in line else ("" if is_asm else line)
        for rx, what in PATTERNS:
            if what.startswith("the history name") and rel in HISTORY_NAME_OK:
                continue
            if rx.search(text):
                bad.append("%s:%d: %s: %s" % (rel, n, what, line.rstrip()[:160]))
    return bad


SAMPLES_BAD = ["/* speed work S6a */", "| see S8d", "(N-006)", "X-019's table", "the U06 study",
               "fixed in #4116", "profile A4 had", "the chess lane", "the coordinator's priority",
               "an internal note", "ENGINEERING-LOG", "CHESS040 0.2"]
SAMPLES_GOOD = ["\tmoveq #127,d0", "values P1 N3 B3 R5 Q9", "bench d6 signature d9cad803",
                "the 68040 at 33 MHz", "S = the stop square", "T(A0,S1)", "EK-VT3XX-GP-002"]


def self_test():
    ok = True
    for s in SAMPLES_BAD:
        if not any(rx.search(s) for rx, _ in PATTERNS):
            print("self-test: not caught: %r" % s)
            ok = False
    for s in SAMPLES_GOOD:
        hit = [w for rx, w in PATTERNS if rx.search(s)]
        if hit:
            print("self-test: false finding (%s): %r" % (hit[0], s))
            ok = False
    print("lint_public self-test: %s" % ("pass" if ok else "FAIL"))
    return 0 if ok else 1


def main():
    if sys.argv[1:] == ["--self-test"]:
        return self_test()
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    bad = []
    for path in text_files(root):
        rel = os.path.relpath(path, root)
        if rel == os.path.join("tools", "lint_public.py"):
            continue                    # the patterns themselves
        bad += scan(path, rel)
    for b in bad:
        print(b)
    print("lint_public: %d finding%s" % (len(bad), "" if len(bad) == 1 else "s"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
