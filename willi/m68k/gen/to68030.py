#!/usr/bin/env python3
"""Willi's 68020-030 routine set: the 68020-040 routines with the instruction forms the 68020 and
68030 run faster.

Why (17 Dec 2026): the routines were scheduled on the 68040, where an instruction with a long
immediate operand costs what its register form costs (one clock, MC68040UM section 10). The 68020
and 68030 fetch the immediate as part of the instruction's effective address (MC68020UM 9.2.2,
MC68030UM 11.6.2): CMPI.L #n,Dn takes 6 clocks in the 68030's cache case against 2 for CMP.L
Dm,Dn, and 2 more for MOVEQ #n,Dm. On the project's 68030 model the routines spend some 460
clocks a node in such instructions. This module rewrites them where the meaning cannot change,
for the 68020 and 68030 only; the 68040's set keeps the forms that suit it.

Rules (each leaves every register, the memory and the condition codes as they were):
  * ADDA.W #n,An  ->  LEA n(An),An. Neither touches the condition codes; 4 clocks against 6.
  * CMP.x #0,Dn   ->  TST.x Dn. Both set N and Z from the value and clear V and C.
  * CMP.L, AND.L, OR.L, EOR.L, ADD.L, SUB.L #n,Dn with -128 <= n <= 127 (AND: 0 <= n), when a
    data register Dt is free there (its value is dead after the instruction, along every path,
    and the instruction does not name it): MOVEQ #n,Dt, then the register form. MOVEQ sets N and
    Z and clears V and C, which the operation sets again; X is untouched by MOVEQ and set as
    before by ADD and SUB. Dt is free only where the liveness analysis of to68000.py says so;
    since a routine's return reads every register the C caller keeps, a register the routine
    neither saves nor writes is never free, so the rewrite cannot reach a register of the caller.
    (The analysis counts every data register as read by a return, so that a register is taken
    only where the routine itself writes it again before any use.)

The rewrite is applied to the routines' text as the generator writes it (MIT syntax); the output
is MIT syntax for GNU as (-m68020 / -m68030). Every rule's site is counted in the file's head.

Our own code, MIT licence.
"""
import re
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from to68000 import Insn, liveness  # noqa: E402

DREGS = ["d%d" % i for i in range(8)]
IMM_OPS = {"cmpl", "andl", "orl", "eorl", "addl", "subl"}
ZERO_CMP = {"cmpl": "tstl", "cmpw": "tstw", "cmpb": "tstb"}


def imm_value(op):
    try:
        return int(op[1:], 0)
    except ValueError:
        return None


def transform(text, name):
    """The 68020-040 text of one routine file -> its 68020-030 text."""
    lines = text.splitlines()
    insns, labels, slots = [], {}, []
    for line in lines:
        s = line.strip()
        if not s or s.startswith("|") or s.startswith("."):
            slots.append(("raw", line))
        elif s.endswith(":"):
            labels[s[:-1]] = len(insns)
            slots.append(("label", line))
        else:
            slots.append(("insn", len(insns)))
            insns.append(Insn(len(insns), line))
    # A return keeps every register: a routine's own callers inside the file (the quiescence's recursion)
    # may rely on more than the C convention preserves, so a register counts as free only where
    # the routine itself writes it again before any use.
    for ins in insns:
        if ins.op == "rts":
            ins.uses = set(DREGS) | ins.uses
    live_out, _ = liveness(insns, labels)
    counts = {"lea": 0, "tst": 0, "moveq": 0}
    out_of = {}
    for i, ins in enumerate(insns):
        op, p = ins.op, ins.p
        if op == "addaw" and p[0][0] == "imm" and p[1][0] == "reg":
            out_of[i] = ["\tlea %s@(%s),%s" % (p[1][1], ins.ops[0][1:], p[1][1])]
            counts["lea"] += 1
            continue
        if op in ZERO_CMP and len(p) == 2 and p[0][0] == "imm" and imm_value(ins.ops[0]) == 0 \
                and p[1][0] == "reg" and p[1][1].startswith("d"):
            out_of[i] = ["\t%s %s" % (ZERO_CMP[op], p[1][1])]
            counts["tst"] += 1
            continue
        if op in IMM_OPS and len(p) == 2 and p[0][0] == "imm" and p[1][0] == "reg" \
                and p[1][1].startswith("d"):
            n = imm_value(ins.ops[0])
            if n is None or not -128 <= n <= 127 or (op == "andl" and n < 0):
                continue
            if op in ("addl", "subl") and 1 <= n <= 8:
                continue                        # ADDQ/SUBQ are the generator's own choice
            named = ins.uses | ins.defs
            free = [r for r in DREGS if r not in live_out[i] and r not in named]
            if not free:
                continue
            t = free[0]
            out_of[i] = ["\tmoveq #%d,%s" % (n, t), "\t%s %s,%s" % (op, t, p[1][1])]
            counts["moveq"] += 1
    out = ["| 68020-030 forms (m68k/gen/to68030.py): %d LEA for ADDA.W #, %d TST for CMP #0, "
           "%d MOVEQ for a long immediate" % (counts["lea"], counts["tst"], counts["moveq"])]
    for kind, v in slots:
        if kind == "insn":
            out.extend(out_of.get(v, [insns[v].text]))
        else:
            out.append(v)
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    for path in sys.argv[1:]:
        sys.stdout.write(transform(open(path).read(), os.path.basename(path)))
