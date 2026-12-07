#!/usr/bin/env python3
"""dp2200asm.py: a two-pass assembler for Datapoint 2200 assembly language.

Written for this analysis from the published documentation only:
- syntax and directives: Datapoint 2200 Programmers' Manual (Computer Terminal Corporation, August 1971),
  Section 4 "The Assembler", printed pp. 4-1 to 4-4 (PDF pp. 59-62);
- mnemonics and opcodes: Datapoint 2200 Reference Manual, Part 4, Table 4-4 (printed pp. 4-16 to 4-18).

Syntax (Programmers' Manual p. 4-1):
- A line beginning with a period is a comment line.
- A non-space in column 1 starts a label of up to 6 characters (a letter or $, then letters, digits or $).
- The fields are separated by one or more spaces: label, instruction, operand expression, comment.
  An instruction without an operand takes the rest of its line as comment.
Expressions (p. 4-2): numbers are decimal unless they have a leading zero, which makes them octal.
'x' is a character (its last character counts; parity bit zero). The operators + and - and >8 (the
high byte) are evaluated left to right with equal priority. * is the location counter (an addition
for listings: the manual's SET directive needs one).
Directives (pp. 4-2, 4-3): EQU, SET (origin), SK (skip), TP (to the next page), DC (bytes; a string
in a DC gives all its characters), DA (an address, low byte first), RP (repeat the next line), END.
Compound instructions (p. 4-3): HL sym and DE sym load L then H (E then D) with the symbol's value,
the order the manual's Section 9 listing shows (LL, then LH).

usage: dp2200asm.py SOURCE.asm [-o image.bin] [--list listing.txt]
The output image is 16 KiB; a .map file beside it lists the assembled ranges.
"""
import re, sys, argparse

REG = 'ABCDEHLM'
ALU = ['AD', 'AC', 'SU', 'SB', 'ND', 'XR', 'OR', 'CP']
FF = ['C', 'Z', 'S', 'P']
EXC = {'ADR': 0o121, 'STATUS': 0o123, 'DATA': 0o125, 'WRITE': 0o127, 'COM1': 0o131, 'COM2': 0o133,
       'COM3': 0o135, 'COM4': 0o137, 'BEEP': 0o151, 'CLICK': 0o153, 'DECK1': 0o155, 'DECK2': 0o157,
       'RBK': 0o161, 'WBK': 0o163, 'BSP': 0o167, 'SF': 0o171, 'SB': 0o173, 'REWND': 0o175, 'REWIND': 0o175,
       'TSTOP': 0o177}

def opcode_table():
    """mnemonic -> (opcode, operand kind) with kinds '' (none), 'imm' (byte), 'addr' (two bytes, LSP first)."""
    t = {}
    for d in range(7):
        t['L' + REG[d]] = (0o006 | d << 3, 'imm')                 # load immediate, d = 7 not allowed (p. 4-2)
    for i, a in enumerate(ALU):
        t[a] = (0o004 | i << 3, 'imm')                             # ALU immediate
        for s in range(8):
            t[a + REG[s]] = (0o200 | i << 3 | s, '')               # ALU register / memory
    for d in range(8):
        for s in range(8):
            if d == 7 and s == 7: continue                         # LMM is HALT
            t['L' + REG[d] + REG[s]] = (0o300 | d << 3 | s, '')
    t['NOP'] = (0o300, '')
    for c in range(4):
        t['JF' + FF[c]] = (0o100 | c << 3, 'addr'); t['JT' + FF[c]] = (0o140 | c << 3, 'addr')
        t['CF' + FF[c]] = (0o102 | c << 3, 'addr'); t['CT' + FF[c]] = (0o142 | c << 3, 'addr')
        t['RF' + FF[c]] = (0o003 | c << 3, ''); t['RT' + FF[c]] = (0o043 | c << 3, '')
    t.update({'JMP': (0o104, 'addr'), 'CALL': (0o106, 'addr'), 'RETURN': (0o007, ''), 'RET': (0o007, ''),
              'SLC': (0o002, ''), 'SRC': (0o012, ''), 'HALT': (0o377, ''), 'INPUT': (0o101, ''),
              'BETA': (0o020, ''), 'ALPHA': (0o030, ''), 'DI': (0o040, ''), 'EI': (0o050, ''),
              'POP': (0o060, ''), 'PUSH': (0o070, '')})
    return t
OPS = opcode_table()
LABEL = re.compile(r'^[A-Z$][A-Z0-9$]{0,5}$')

class AsmError(Exception): pass

def evaluate(expr, sym, loc, strict):
    """Left-to-right evaluation of numbers, 'c', symbols, * with + - and >8 (p. 4-2)."""
    toks = re.findall(r"'(?:#.|[^'])*'|>8|[+-]|[A-Z$][A-Z0-9$]*|\d+|\*", expr)
    if ''.join(toks) != expr.replace(' ', ''):
        raise AsmError(f'bad expression {expr!r}')
    val, op = 0, '+'
    for t in toks:
        if t in '+-' and t:
            op = t; continue
        if t == '>8':
            val = (val >> 8) & 0xff; continue
        if t.startswith("'"):
            body = re.sub(r'#(.)', r'\1', t[1:-1]); v = ord(body[-1]) & 0x7f if body else 0
        elif t == '*':
            v = loc
        elif t[0].isdigit():
            v = int(t, 8) if len(t) > 1 and t[0] == '0' else int(t, 10)
        else:
            if t not in sym:
                if strict: raise AsmError(f'undefined symbol {t}')
                v = 0
            else:
                v = sym[t]
        val = val + v if op == '+' else val - v
    return val

def split_fields(line):
    """-> (label, instruction, operand, comment) per the field rules of p. 4-1."""
    if not line.strip() or line.startswith('.'):
        return None
    label = ''
    if line[0] != ' ':
        label, _, line = line.partition(' ')
    parts = line.strip().split(None, 1)
    if not parts:
        return (label, '', '', '')
    instr = parts[0].upper()
    rest = parts[1] if len(parts) > 1 else ''
    kind = OPS[instr][1] if instr in OPS else ('op' if instr in ('EQU', 'SET', 'SK', 'TP', 'DC', 'DA', 'RP', 'END', 'HL', 'DE', 'EX') else '?')
    if kind == '' or instr == 'TP':
        return (label, instr, '', rest)
    # the operand runs to the first space that is not inside a string
    m = re.match(r"((?:'(?:#.|[^'])*'|[^ '])*)\s*(.*)$", rest)
    return (label, instr, m.group(1), m.group(2))

def assemble(lines):
    sym, out = {}, {}
    listing = []
    for pas in (1, 2):
        loc, repeat = 0, 0
        pending_rp = 0
        i = 0
        while i < len(lines):
            raw = lines[i].rstrip('\n'); i += 1
            f = split_fields(raw)
            if f is None:
                if pas == 2: listing.append((None, b'', raw))
                continue
            label, instr, operand, _ = f
            times = pending_rp or 1; pending_rp = 0
            for _ in range(times):
                start = loc; code = b''
                if label:
                    if not LABEL.match(label): raise AsmError(f'line {i}: illegal label {label!r}')
                    if instr != 'EQU':
                        if pas == 1 and label in sym: raise AsmError(f'line {i}: label {label} defined twice (D flag)')
                        sym[label] = loc
                ev = lambda e: evaluate(e, sym, loc, pas == 2)
                if instr == 'EQU':
                    sym[label] = ev(operand)
                elif instr == 'SET':
                    loc = ev(operand); start = loc
                elif instr == 'SK':
                    loc += ev(operand)
                elif instr == 'TP':
                    loc = (loc + 255) & ~255
                elif instr == 'RP':
                    pending_rp = ev(operand)
                elif instr == 'END':
                    i = len(lines)
                elif instr == 'DC':
                    items = re.findall(r"'(?:#.|[^'])*'|[^,]+", operand)
                    for it in items:
                        if it.startswith("'") and it.endswith("'") and len(it) > 2:
                            code += bytes(ord(c) & 0x7f for c in re.sub(r'#(.)', r'\1', it[1:-1]))
                        else:
                            code += bytes([ev(it) & 0xff])
                elif instr == 'DA':
                    v = ev(operand); code = bytes([v & 0xff, (v >> 8) & 0xff])
                elif instr in ('HL', 'DE'):
                    v = ev(operand)
                    lo, hi = ((0o066, 0o056) if instr == 'HL' else (0o046, 0o036))
                    code = bytes([lo, v & 0xff, hi, (v >> 8) & 0xff])
                elif instr == 'EX':
                    name = operand.upper()
                    code = bytes([EXC[name] if name in EXC else 0o121 + 2 * (ev(operand) - 1)])
                elif instr in OPS:
                    op, kind = OPS[instr]
                    if kind == 'imm': code = bytes([op, ev(operand) & 0xff])
                    elif kind == 'addr':
                        v = ev(operand); code = bytes([op, v & 0xff, (v >> 8) & 0xff])
                    else: code = bytes([op])
                elif instr:
                    raise AsmError(f'line {i}: unknown instruction {instr} (I flag)')
                if pas == 2:
                    for k, b in enumerate(code):
                        a = (loc + k) & 0x3fff
                        if a in out: raise AsmError(f'line {i}: address {a:04x} assembled twice')
                        out[a] = b
                    listing.append((start if (code or label or instr == 'SET') else None, code, raw))
                loc += len(code)
    return out, sym, listing

def ranges(out):
    rs = []
    for a in sorted(out):
        if rs and a == rs[-1][1] + 1: rs[-1][1] = a
        else: rs.append([a, a])
    return rs

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src'); ap.add_argument('-o'); ap.add_argument('--list')
    a = ap.parse_args()
    out, sym, listing = assemble(open(a.src, encoding='ascii').readlines())
    if a.o:
        img = bytearray(0x4000)
        for k, v in out.items(): img[k] = v
        open(a.o, 'wb').write(img)
        open(a.o + '.map', 'w').write(' '.join(f'{lo:04x}-{hi:04x}' for lo, hi in ranges(out)) + '\n')
    if a.list:
        with open(a.list, 'w') as f:
            for start, code, raw in listing:
                addr = f'{start:06o}' if start is not None else '      '
                f.write(f"{addr} {' '.join(f'{b:03o}' for b in code[:3]):<11s} {raw}\n")
    print(f'{len(out)} bytes in {len(ranges(out))} ranges, {len(sym)} symbols')

if __name__ == '__main__':
    main()
