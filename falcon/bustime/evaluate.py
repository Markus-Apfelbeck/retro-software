#!/usr/bin/env python3
"""evaluate: what a BUSTIME.TXT says about the video.

  python3 evaluate.py BUSTIME.TXT...

One line for each measurement: the cost of an instruction in each loop, in clocks of 16 MHz, and, from the loop that reads
long words, the part of the time in which the processor waited for the memory and the clocks that a burst of the video
cost it. The fastest place of the first mode, which lies in the border, counts as a memory without video.

The number of bursts follows from the video registers. Atari's papers describe bursts of 34 words: two before a line, then
one for each buffer that runs empty while the line is open; the picture is eight words behind.

MIT licence, see LICENSE at the top of the repository.
"""
import re
import sys

BURST = 34                      # words
CLOCKS = 26.11                  # clocks of 16.0425 MHz in one step of the report, 4 periods of 2.4576 MHz


def measurements(lines):
    mode = sound = ""
    registers, field, loops = {}, 0, {}
    for line in lines:
        if line.startswith("== "):
            mode = line[3:].rsplit(", mode", 1)[0]
        elif line.startswith("registers "):
            registers = {k: int(v, 16) for k, v in (r.split("=") for r in line.split()[1:])}
        elif m := re.match(r"field +(\d+) steps, sound (.*)", line):
            field, sound, loops = int(m[1]), m[2].strip(), {}
        elif m := re.match(r"(\S+) +([\d.]+) \|([ \d]+)$", line.rstrip()):
            loops[m[1]] = float(m[2]), [int(t) for t in m[3].split()]
            if m[1] == "fetch":
                yield mode, sound, registers, field, loops


def main(paths):
    if not paths:
        raise SystemExit(__doc__.split("\n\n")[1])
    for path in paths:
        print(path)
        free = None
        with open(path, encoding="latin-1") as f:
            for mode, sound, registers, field, loops in measurements(f):
                times = loops["read.l"][1]
                free = free or min(times)
                waited = 1 - sum(free / t for t in times) / len(times)
                words = registers["8210"]
                lines = (registers["82AA"] - registers["82A8"]) // 2
                bursts = (2 + max(words - 8, 0) // BURST) * lines
                costs = "  ".join("%s %5.2f" % (name, cost) for name, (cost, _) in loops.items())
                print("  %-24s sound %-8s %3d words, %3d lines | %s | waited %4.1f %%, %4.1f clocks a burst"
                      % (mode, sound, words, lines, costs, 100 * waited, waited * field * CLOCKS / bursts))


if __name__ == "__main__":
    main(sys.argv[1:])
