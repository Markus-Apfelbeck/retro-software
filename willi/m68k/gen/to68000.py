#!/usr/bin/env python3
"""Translate Willi's generated 68020-040 routines into 68000 code for D-NIX's assembler.

Why (15 Dec 2026): the DIAB DS90-10 (MC68010, D-NIX 5.3) runs the same C core as the NeXT, and
its profile has the same hot spots, so it takes the same routines. One generator
(gen_asm68k.py) and one ASM68K_CHECK scheme serve both machines; this module is the 68000 back
end, and gen_asm68k.py writes its output to m68k/68000/.

The 68000 and 68010 lack three things the 68040 routines use:
  * the scaled index (a0@(4,d1:l:4)): the index is shifted first (asll #2, which is exact for
    the small square numbers the routines index with), in place when the register is dead
    after the instruction, else in the destination register when that is a free data register.
    A liveness analysis over the routine's flow graph decides; anything else is refused.
  * an index displacement beyond 8 bits (a4@(924,d1:l)): an lea is split into movea/adda/lea,
    which leave the condition codes alone; a memory operand with such a displacement is refused.
  * extbl: written as extw + extl. mulsl, divsl, bit fields and tst of an address register
    are refused (evaluate has a 68000 form of its phase blend in the generator).
  * with a spare address register (one the routine saves and never uses, named by the
    generator: a6 in make/unmake, a3 in gives_check) every indexed operand the rules above
    cannot express is addressed through it: movea idx, adda twice, adda base, then a 16-bit
    displacement. The condition codes stay untouched.
Every refusal names the line: the generator then writes a 68000 form of that site (target
switch in gen_asm68k.py), so the 68040 output stays byte for byte what the NeXT validated.
Checked on the DS90 (15 Dec 2026): all nine routines pass the ASM68K_CHECK bench d4
(signature d1ace407).

D-NIX `as` syntax, as measured on the DS90 (15 Dec 2026): Motorola
operands `4(a0)`, `(a0)+`, `-(a7)`, `0(a0,d0)` (the index without a suffix is a long index;
`d0.l` and `d0.w` are rejected), mnemonics `movl movw movb moveml`, register lists
`#<d2,d3,a2>` in the same order both ways, `#0x..` hex immediates, `|` comments, a leading
underscore on C names. Mnemonics this module could not yet confirm (dbra, the adda forms,
.align) were confirmed on the DS90 the same day.

Our own code, MIT licence.
"""
import re

DREGS = ["d%d" % i for i in range(8)]
AREGS = ["a%d" % i for i in range(7)]
ALL = set(DREGS + AREGS)
CALLEE_SAVED = set(DREGS[2:] + AREGS[2:])

MNEMONIC = {"movel": "movl", "movew": "movw", "moveb": "movb", "moveal": "movl",
            "moveaw": "movw", "addal": "addl", "addaw": "addw", "subal": "subl",
            "subaw": "subw", "cmpal": "cmpl", "cmpaw": "cmpw",
            # D-CC spells the 16-bit multiply and divide without a size (its own output, 15 Dec 2026)
            "mulsw": "muls", "muluw": "mulu", "divsw": "divs", "divuw": "divu"}
REFUSED = ("mulsl", "mulul", "divsl", "divul", "extbl", "bfextu", "bfexts", "bfins", "bfffo",
           "bftst", "bfset", "bfclr", "cas", "chk2", "cmp2", "rtd", "pack", "unpk")
# Confirmed on the DS90 (15 Dec 2026): dbra, addl/addw into an address register,
# .align 1; muls/divs as D-CC writes them.
UNCONFIRMED = ()

BRANCH = re.compile(r"^(jra|jeq|jne|jgt|jge|jlt|jle|jhi|jls|jcc|jcs|jmi|jpl|jvc|jvs|jbsr|jmp|jsr|bra|beq|bne)$")
COND = re.compile(r"^(jeq|jne|jgt|jge|jlt|jle|jhi|jls|jcc|jcs|jmi|jpl|jvc|jvs|"
                  r"s(eq|ne|gt|ge|lt|le|hi|ls|cc|cs|mi|pl|vc|vs))$")
NOFLAGS = re.compile(r"^(lea|pea|moveml|jra|jmp|jbsr|jsr|rts|dbra|exg|addal|addaw|subal|subaw|moveal|moveaw)$")


class Refused(Exception):
    pass


def split_ops(text):
    ops, depth, cur = [], 0, ""
    for ch in text:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        if ch == "," and depth == 0:
            ops.append(cur.strip())
            cur = ""
        else:
            cur += ch
    if cur.strip():
        ops.append(cur.strip())
    return ops


def reg(name):
    return "a7" if name == "sp" else name


MEM = re.compile(r"^(sp|a[0-7])@(\+|-)?(?:\((-?\d+)(?:,(sp|[ad][0-7]):([lw])(?::([1248]))?)?\))?$")


def parse(op):
    """('reg', r) | ('imm', text) | ('mem', base, mode, disp, index, size, scale) | ('abs', text)."""
    if reg(op) in ALL | {"a7"}:
        return ("reg", reg(op))
    if op.startswith("#"):
        return ("imm", op)
    m = MEM.match(op)
    if m:
        base, mode, disp, idx, size, scale = m.groups()
        return ("mem", reg(base), mode or "", int(disp or 0), reg(idx) if idx else None,
                size, int(scale or 1))
    return ("abs", op)


def regs_in(p):
    if p[0] == "reg":
        return {p[1]}
    if p[0] == "mem":
        return {p[1]} | ({p[4]} if p[4] else set())
    return set()


def mask_regs(mask, predec):
    """moveml mask -> register list, in the d0..d7, a0..a7 order."""
    bits = int(mask[1:], 0)
    names = DREGS + AREGS + ["a7"]
    out = []
    for i in range(16):
        bit = 15 - i if predec else i
        if bits >> bit & 1:
            out.append(names[i])
    return out


class Insn:
    def __init__(self, n, text):
        self.n, self.text = n, text
        body = text.strip()
        parts = body.split(None, 1)
        self.op = parts[0]
        self.ops = split_ops(parts[1]) if len(parts) > 1 else []
        self.p = [parse(o) for o in self.ops]
        self.uses, self.defs = self.effects()

    def effects(self):
        op, p = self.op, self.p
        uses, defs = set(), set()
        if op == "moveml":
            if p[1][0] == "mem" and p[1][2] == "-":
                uses |= set(mask_regs(self.ops[0], True)) | {"a7"}
            elif p[1][0] == "mem":             # a block store: registers to memory
                uses |= set(mask_regs(self.ops[0], False)) | regs_in(p[1])
            elif p[0][0] == "mem" and p[0][2] != "+":   # a block load from memory
                defs |= set(mask_regs(self.ops[1], False))
                uses |= regs_in(p[0])
            else:
                defs |= set(mask_regs(self.ops[1], False))
                uses.add("a7")
            return uses, defs
        if op == "rts":
            return {"d0"} | CALLEE_SAVED, set()
        if op in ("jra", "jmp") and self.ops and not self.ops[0].startswith("L"):
            return set(CALLEE_SAVED), set()   # tail jump to a C function: args on the stack
        if op in ("jbsr", "jsr"):
            return set(ALL), {"d0", "d1", "a0", "a1"}
        for q in p:                            # address registers inside memory operands
            if q[0] == "mem":
                uses |= regs_in(q)
                if q[2]:
                    defs.add(q[1])
        if op == "dbra":
            return uses | {p[0][1]}, defs | {p[0][1]}
        if op == "exg":
            return uses | {p[0][1], p[1][1]}, defs | {p[0][1], p[1][1]}
        if not p:
            return uses, defs
        dst = p[-1]
        srcs = p[:-1]
        for q in srcs:
            if q[0] == "reg":
                uses.add(q[1])
        if op.startswith(("cmp", "tst", "btst")):
            if dst[0] == "reg":
                uses.add(dst[1])
            return uses, defs
        if dst[0] == "reg":
            r = dst[1]
            full = (op in ("moveq", "lea") or op.endswith("l") and op.startswith("move")
                    or op.startswith("movea") or r.startswith("a") and op.startswith("move")
                    or op == "clrl")
            if not full:
                uses.add(r)
            defs.add(r)
        return uses, defs


def liveness(insns, labels):
    """Live-out register sets for every instruction (backward dataflow to a fixed point)."""
    n = len(insns)
    succ = []
    for i, ins in enumerate(insns):
        s = []
        if BRANCH.match(ins.op) or ins.op == "dbra":
            target = ins.ops[-1]
            if target in labels:
                s.append(labels[target])
            if ins.op not in ("jra", "jmp", "bra") and i + 1 < n:
                s.append(i + 1)
        elif ins.op == "rts":
            pass
        elif i + 1 < n:
            s.append(i + 1)
        succ.append(s)
    live_in = [set() for _ in insns]
    live_out = [set() for _ in insns]
    changed = True
    while changed:
        changed = False
        for i in range(n - 1, -1, -1):
            out = set()
            for j in succ[i]:
                out |= live_in[j]
            inn = insns[i].uses | (out - insns[i].defs)
            if out != live_out[i] or inn != live_in[i]:
                live_out[i], live_in[i] = out, inn
                changed = True
    return live_out, succ


def flags_read_before_set(insns, succ, i, seen=None):
    """Does some path from after instruction i read the condition codes before setting them?"""
    seen = seen if seen is not None else set()
    for j in succ[i]:
        if j in seen:
            continue
        seen.add(j)
        op = insns[j].op
        if COND.match(op):
            return True
        if NOFLAGS.match(op) or op.startswith("movea") or (
                op.startswith(("add", "sub", "move")) and insns[j].p
                and insns[j].p[-1][0] == "reg" and insns[j].p[-1][1].startswith("a")):
            if flags_read_before_set(insns, succ, j, seen):
                return True
            continue
        # any other instruction sets the flags
    return False


def fmt(p):
    kind = p[0]
    if kind == "reg" or kind == "imm" or kind == "abs":
        return p[1]
    _, base, mode, disp, idx, size, scale = p
    if mode == "+":
        return "(%s)+" % base
    if mode == "-":
        return "-(%s)" % base
    if idx:
        if scale != 1 or size != "l":
            raise Refused("index %s:%s:%d not expressible" % (idx, size, scale))
        if not -128 <= disp <= 127:
            raise Refused("index displacement %d beyond 8 bits" % disp)
        return "%d(%s,%s)" % (disp, base, idx)
    return "%d(%s)" % (disp, base) if disp else "(%s)" % base


def dcc_list(regs):
    """D-CC writes the address registers first, then the data registers, without ranges."""
    return ",".join(sorted(regs, key=lambda r: (r[0] != "a", r)))


def emit(op, ops):
    op = MNEMONIC.get(op, op)
    return "\t%s %s" % (op, ",".join(ops)) if ops else "\t" + op


def shift_for(scale):
    return {1: 0, 2: 1, 4: 2, 8: 3}[scale]


def translate_insn(ins, live_out, insns, succ, i, spare=None):
    op = ins.op
    if op == "extbl":                            # byte to long in two steps, same flags
        return ["\textw %s" % ins.ops[0], "\textl %s" % ins.ops[0]]
    if op in REFUSED:
        raise Refused("%s has no 68000 form" % op)
    if op.startswith("tst") and ins.p and ins.p[0][0] == "reg" and ins.p[0][1].startswith("a"):
        raise Refused("tst of an address register is 68020+")
    if op == "moveml":
        if ins.p[1][0] == "mem" and ins.p[1][2] == "-":
            return ["\tmoveml #<%s>,-(a7)" % dcc_list(mask_regs(ins.ops[0], True))]
        if ins.p[1][0] == "mem":                 # a block store (17 Dec 2026)
            return ["\tmoveml #<%s>,%s" % (dcc_list(mask_regs(ins.ops[0], False)), fmt(ins.p[1]))]
        if ins.p[0][2] != "+":                   # a block load
            return ["\tmoveml %s,#<%s>" % (fmt(ins.p[0]), dcc_list(mask_regs(ins.ops[1], False)))]
        return ["\tmoveml (a7)+,#<%s>" % dcc_list(mask_regs(ins.ops[1], False))]
    if op in ("jra",) and ins.ops and not ins.ops[0].startswith("L"):
        return ["\tjmp %s" % ins.ops[0]]
    scaled = [k for k, q in enumerate(ins.p)
              if q[0] == "mem" and q[4] and (q[6] != 1 or not -128 <= q[3] <= 127)]
    if not scaled:
        return [emit(op, [fmt(q) for q in ins.p])]
    if len(scaled) > 1:
        raise Refused("two indexed operands")
    k = scaled[0]
    _, base, mode, disp, idx, size, scale = ins.p[k]
    if size != "l":
        raise Refused("word index")
    sh = shift_for(scale)
    dst = ins.p[-1]
    if op == "lea":                              # movea/adda/lea: the flags stay as they were
        an = dst[1]
        out = []
        if an == idx:
            raise Refused("lea into its own index register")
        if an == base:
            out += ["\taddl %s,%s" % (idx, an)] * scale
        else:
            out.append("\tmovl %s,%s" % (idx, an))
            out += ["\taddl %s,%s" % (an, an)] * sh
            out.append("\taddl %s,%s" % (base, an))
        if disp:
            out.append("\tlea %d(%s),%s" % (disp, an, an))
        return out
    def via_spare():
        """The whole address in the spare address register: movea/adda only, no flags."""
        if spare in (base, idx) or spare in regs_in(dst) and k != len(ins.p) - 1:
            raise Refused("spare register %s in the operand" % spare)
        new = list(ins.p)
        new[k] = ("mem", spare, "", disp, None, None, 1)
        return (["\tmovl %s,%s" % (idx, spare)] + ["\taddl %s,%s" % (spare, spare)] * sh
                + ["\taddl %s,%s" % (base, spare), emit(op, [fmt(q) for q in new])])
    if not -128 <= disp <= 127:
        if spare:
            return via_spare()
        raise Refused("memory operand with index displacement %d" % disp)
    sets_flags = not (NOFLAGS.match(op) or (dst[0] == "reg" and dst[1].startswith("a")))
    if not sets_flags and flags_read_before_set(insns, succ, i):
        if spare:
            return via_spare()
        raise Refused("pre-shift would change flags read later")
    if not idx.startswith("d"):
        raise Refused("scaled address-register index")
    # In place: the index is dead afterwards, or this very instruction (a long move) overwrites
    # it; and no other operand of the instruction reads it.
    full_move = op in ("movel", "moveal") and k != len(ins.p) - 1
    overwrites_idx = full_move and dst == ("reg", idx)
    others = [q for j, q in enumerate(ins.p) if j != k and not (overwrites_idx and q is dst)]
    reads_idx_elsewhere = any(idx in regs_in(q) for q in others)
    if (idx not in live_out or overwrites_idx) and not reads_idx_elsewhere:
        new = list(ins.p)
        new[k] = ("mem", base, "", disp, idx, "l", 1)
        return ["\tasll #%d,%s" % (sh, idx)] * (1 if sh else 0) + [emit(op, [fmt(q) for q in new])]
    # the index lives on: shift a copy into the destination, a data register not otherwise read
    if full_move and dst[0] == "reg" and dst[1].startswith("d") and dst[1] != base:
        t = dst[1]
        new = list(ins.p)
        new[k] = ("mem", base, "", disp, t, "l", 1)
        return ["\tmovl %s,%s" % (idx, t), "\tasll #%d,%s" % (sh, t), emit(op, [fmt(q) for q in new])]
    if spare:
        return via_spare()
    raise Refused("index %s is live after the instruction and there is no free register" % idx)


def translate(text, name, spare=None, rebase=None):
    """68040 routine text (MIT syntax) -> D-NIX 68000 text. Raises SystemExit on a refusal.

    spare: an address register the routine saves and never uses (gen_asm68k.py names it);
    with one, any indexed operand the 68000 cannot address directly goes through it.
    rebase: (register, offset): the register holds the Board pointer plus offset from its
    load on, and every displacement from it is lowered by offset, so that the indexed
    Board arrays fall within the 68000's 8-bit index displacement (make/unmake, 15 Dec 2026,
    after the DS90 profile showed make_move gaining least). The register may only be loaded
    from the stack (the argument) and only be used as a base."""
    if spare:
        body = [l.split("|")[0] for l in text.splitlines()]
        if any(re.search(r"\b%s\b" % spare, l) for l in body if "moveml" not in l):
            raise SystemExit("to68000 %s: spare register %s is used" % (name, spare))
        saves = [l for l in body if "moveml" in l and "sp@-" in l]
        if not saves or any(spare not in mask_regs(l.split()[1].split(",")[0], True)
                            for l in saves):
            raise SystemExit("to68000 %s: spare register %s is not saved" % (name, spare))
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
    if rebase:
        rr, off = rebase
        for ins in insns:
            for j, q in enumerate(ins.p):
                if q[0] == "mem" and q[1] == rr:
                    if q[2]:
                        raise SystemExit("to68000 %s: %s: rebased register moved" % (name, ins.text.strip()))
                    ins.p[j] = q[:3] + (q[3] - off,) + q[4:]
                elif q[0] == "mem" and q[4] == rr or q[0] == "reg" and q[1] == rr and not (
                        j == len(ins.p) - 1 and ins.op == "movel" and ins.p[0][0] == "mem"
                        and ins.p[0][1] == "a7"):
                    raise SystemExit("to68000 %s: %s: rebased register used as a value"
                                     % (name, ins.text.strip()))
    live_out, succ = liveness(insns, labels)
    out = ["| 68000 form for D-NIX as (m68k/gen/to68000.py from the 68020-040 routine); do not edit."]
    for kind, v in slots:
        if kind == "raw" or kind == "label":
            out.append(v)
            continue
        ins = insns[v]
        try:
            out += translate_insn(ins, live_out[v], insns, succ, v, spare)
            if rebase and ins.p and ins.p[-1] == ("reg", rebase[0]):
                out.append("\tlea %d(%s),%s" % (rebase[1], rebase[0], rebase[0]))
        except Refused as e:
            raise SystemExit("to68000 %s: %s: %s" % (name, ins.text.strip(), e))
    for line in out:                       # nothing of the MIT syntax may survive
        code = line.split("|")[0]
        if re.search(r"@|:[lw]\b|\bsp\b|[a-z]+@", code) or re.search(r"\bmove[lwb]\b", code):
            raise SystemExit("to68000 %s: untranslated: %s" % (name, line.strip()))
    return "\n".join(out) + "\n"
