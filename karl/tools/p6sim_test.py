#!/usr/bin/env python3
"""p6sim_test.py P6SIM: small loops whose clocks on a P6 follow from Intel's rules (242816-003), run in the simulator.

Each body stands 64 times in a loop of 200 turns; the clocks of one body must lie in the given range.
Our own code, MIT licence.
"""
import pathlib
import subprocess
import sys
import tempfile

CASES = [
    # name, body, lowest and highest clocks, why
    ("one chain of additions", "addl %eax, %ebx\n", 0.95, 1.1, "latency 1"),
    ("two chains", "addl $1, %eax\naddl $1, %ebx\n", 0.95, 1.1, "two integer units"),
    ("three chains", "addl $1, %eax\naddl $1, %ebx\naddl $1, %esi\n", 1.45, 1.7, "two integer units"),
    ("two shifts", "shll $1, %eax\nshll $1, %ebx\n", 1.95, 2.1, "shifts on port 0 only"),
    ("multiplications", "imull %eax, %eax\n", 3.95, 4.1, "latency 4"),
    ("a chain of loads", "movl (%esi), %esi\n", 2.95, 3.1, "latency 3"),
    ("two loads", "movl (%esi), %eax\nmovl (%esi), %ebx\n", 1.95, 2.1, "one load port"),
    ("store and load again", "movl %eax, (%esi)\nmovl (%esi), %eax\n", 2.9, 3.2, "the store's data, in its own clock (table 2-1, note 2)"),
    ("narrow store, wide load", "movb %al, (%esi)\nmovl (%esi), %eax\n", 6, 20, "waits until the store has retired"),
    ("partial register", "movb $1, %al\naddl %eax, %ebx\n", 7, 16, "waits until AL's write retires (3-7)"),
    ("cleared first", "xorl %eax, %eax\nmovb $1, %al\naddl %eax, %ebx\n", 1, 2, "no stall after XOR (3-8)"),
    ("4-1-1 decoding, bad", "addl %eax, (%esi)\naddl %ebx, 4(%esi)\n", 1.95, 8, "4 micro-ops: first decoder only"),
    ("conditional moves", "cmovel %eax, %ebx\n", 1.9, 2.1, "2 micro-ops in a chain"),
    ("jumps, taken", "jmp 1f\n.p2align 4\n1:\n", 1.95, 2.6, "one clock lost for each (2-9)"),
    ("jumps, eight in a block", "jmp 1f\n1:\n", 3, 8, "more than the four entries of a set"),
    ("branch, never taken", "testl %esp, %esp\nje 1f\n1:\n", 0.95, 1.3, "guessed"),
    ("branch back, never taken", "1:\ntestl %esp, %esp\nje 1b\n", 0.95, 1.5, "guessed wrong once, then known (2-9)"),
    ("branch, random", "imull $1103515245, %edi\naddl $12345, %edi\nmovl %edi, %eax\nshrl $30, %eax\ntestl $1, %eax\nje 1f\n"
     "nop\n1:\n", 9, 22, "half of the guesses wrong at 10 to 15 clocks, and the chain"),
    ("calls and returns", "call 9f\n", 2, 8, "the return stack"),
]


def main():
    sim, bad = sys.argv[1], 0
    with tempfile.TemporaryDirectory() as folder:
        source, program = pathlib.Path(folder, "t.S"), pathlib.Path(folder, "t")
        for name, body, low, high, why in CASES:
            text = (".globl _start\n_start: movl $cell, %esi\nmovl $200, %ecx\ncall body\nmovl $1, %eax\nxorl %ebx, %ebx\n"
                    "int $0x80\n.p2align 4\n9: ret\n.globl body\nbody: call 9b\n8:\n" + body.replace("9f", "9b") * 64
                    + "decl %ecx\njne 8b\nret\n.data\n.p2align 5\ncell: .long cell, 0, 0, 0\n")
            source.write_text(text, encoding="ascii")
            subprocess.run(["gcc", "-m32", "-nostdlib", "-static", "-no-pie", "-o", program, source], check=True)
            run = subprocess.run([sim, "-f", "body", program], capture_output=True, text=True, check=True)
            clocks = int(run.stderr.split()[-2]) / 12800
            good = low <= clocks <= high
            bad += not good
            print("%-4s %-26s %6.2f clocks (%s to %s: %s)" % ("ok" if good else "BAD", name, clocks, low, high, why))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
