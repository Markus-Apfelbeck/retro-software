#!/usr/bin/env python3
"""dp2200asm.py: a two-pass assembler for Datapoint 2200 assembly language.

Written from the published documentation only:
- syntax and directives: Datapoint 2200 Programmers' Manual (Computer Terminal Corporation, August 1971),
  Section 4 "The Assembler", printed pp. 4-1 to 4-4 (PDF pp. 59-62);
- mnemonics and opcodes: Datapoint 2200 Reference Manual, Part 4, Table 4-4 (printed pp. 4-16 to 4-18).

Two dialects. The default is the Datapoint dialect of the Programmers' Manual, unchanged since the
first version of this tool (7 Dec 2026): sources in it assemble to the same bytes as before.

Datapoint dialect (Programmers' Manual p. 4-1):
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

Extended dialect (an addition of 9 Dec 2026 for larger programs; a source selects it with the
directive EXTENDED on a line of its own, before any code, or the command line with --extended).
Everything of the Datapoint dialect stays valid, and:
- labels of up to 31 characters (letters, digits, $ and _; a label may end in a colon); a label that
  starts with @ is local to the macro expansion it appears in;
- a semicolon outside a string starts a comment anywhere on a line;
- numbers: 0FFH style hexadecimal (a trailing H), 0101B binary (a trailing B), leading-zero octal and
  decimal as in the Datapoint dialect;
- expressions with the usual precedence: ( ), unary - ~, * / %, + -, << >>, &, ^, |, then the comparisons
  = == != <> < > <= >= (1 or 0); HI(x) and LO(x);
  the Datapoint >8 suffix too;
- directives ORG (= SET), DB (= DC), DW (= DA, a list), DS n (skip n), ALIGN n (to a multiple of n),
  ASSERT expr[,"text"] (an error when expr is 0, checked in pass 2), and macros:
      NAME  MACRO a,b      ... body with \\a, \\b (or \\{a} inside a word) ...    ENDM
  invoked as an instruction (NAME x,y); \\@ in a body gives a number unique to the expansion.

usage: dp2200asm.py SOURCE.asm [-o image.bin] [--list listing.txt] [--sym symbols.txt] [--extended]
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
OPS_2200 = OPS

def opcode_table_8008():
    """The Intel 8008's set in this dialect (MCS-8 user's manual, Rev 4, 1973, pp. 8-14). The opcodes the two
    processors share are the same; the 2200's Version II instructions BETA, ALPHA, DI, EI, POP, PUSH and its
    INPUT and EX are not 8008 instructions and are refused. Added: INr/DCr (r = B C D E H L), RLC RRC RAL RAR,
    RST n, INP g (0-7), OUT p (8-31), LMI n (= LM n), HLT (000), and the Micral N processor card's MAS, DMS
    and REI (MICRAL Users Manual, Fig. 2.22, p. 28)."""
    t = {k: v for k, v in OPS_2200.items() if k not in ('BETA', 'ALPHA', 'DI', 'EI', 'POP', 'PUSH', 'INPUT')}
    for d in range(1, 7):
        t['IN' + REG[d]] = (0o000 | d << 3, '')
        t['DC' + REG[d]] = (0o001 | d << 3, '')
    t.update({'RLC': (0o002, ''), 'RRC': (0o012, ''), 'RAL': (0o022, ''), 'RAR': (0o032, ''),
              'RST': (0o005, 'rst'), 'INP': (0o101, 'inp'), 'OUT': (0o101, 'out'),
              'LM': (0o076, 'imm'), 'LMI': (0o076, 'imm'), 'HLT': (0o000, ''), 'HALT': (0o000, ''),
              'MAS': (0o322, ''), 'DMS': (0o366, ''), 'REI': (0o037, '')})
    return t
OPS_8008 = opcode_table_8008()
# the Intel mnemonic of each 8008 opcode in this dialect, for the cross-check with asm8008 (MCS-8 syntax)
INTEL = {}
for _k, (_op, _kind) in OPS_8008.items():
    if _kind == 'imm' and _k not in ('LM', 'LMI'):
        INTEL[_k] = _k + 'I'
INTEL.update({'CALL': 'CAL', 'SLC': 'RLC', 'SRC': 'RRC', 'HALT': 'HLT', 'NOP': 'LAA', 'RETURN': 'RET',
              'LM': 'LMI', 'MAS': 'LCC', 'DMS': 'LLL'})
LABEL = re.compile(r'^[A-Z$][A-Z0-9$]{0,5}$')
XLABEL = re.compile(r'^@?[A-Z$_][A-Z0-9$_]{0,30}$')
DIRECTIVES = ('EQU', 'SET', 'SK', 'TP', 'DC', 'DA', 'RP', 'END', 'HL', 'DE', 'EX')
XDIRECTIVES = ('CPU', 'ORG', 'DB', 'DW', 'DS', 'ALIGN', 'ASSERT')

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

# ---- the extended dialect's expressions: a small precedence parser (no eval) ----
XTOK = re.compile(r"\s*(?:('(?:#.|[^'])*')|(>8(?![0-9A-Z]))|(<<|>>|<=|>=|==|!=|<>|[-+*/%&|^~()=<>])|([0-9][0-9A-F]*[HB]?)|(@?[A-Z$_][A-Z0-9$_]*)|(\*))")

def _number(t):
    if t.endswith('H'):
        return int(t[:-1], 16)
    if t.endswith('B') and re.fullmatch(r'[01]+B', t):
        return int(t[:-1], 2)
    if len(t) > 1 and t[0] == '0':
        return int(t, 8)
    return int(t, 10)

def xevaluate(expr, sym, loc, strict):
    s = expr.strip().upper() if not re.search(r"'", expr) else expr.strip()
    toks, p = [], 0
    while p < len(s):
        if s[p].isspace():
            p += 1; continue
        m = XTOK.match(s, p)
        if not m or m.end() == p:
            raise AsmError(f'bad expression {expr!r}')
        p = m.end()
        for k, g in enumerate(m.groups()):
            if g is not None:
                toks.append((k, g)); break
    pos = [0]
    def peek():
        return toks[pos[0]] if pos[0] < len(toks) else (None, None)
    def take():
        t = peek(); pos[0] += 1; return t
    def atom():
        k, t = take()
        if k is None:
            raise AsmError(f'bad expression {expr!r}')
        if k == 2 and t == '(':
            v = level(0)
            if take()[1] != ')': raise AsmError(f'missing ) in {expr!r}')
        elif k == 2 and t == '*':
            v = loc
        elif k == 2 and t in '-~+':
            v = atom()
            v = -v if t == '-' else (~v if t == '~' else v)
        elif k == 0:
            body = re.sub(r'#(.)', r'\1', t[1:-1]); v = ord(body[-1]) & 0x7f if body else 0
        elif k == 3:
            try:
                v = _number(t.upper())
            except ValueError:
                raise AsmError(f'bad number {t!r}')
        elif k == 5:
            v = loc
        elif k == 4:
            name = t.upper()
            if name in ('HI', 'LO') and peek()[1] == '(':
                take(); a = level(0)
                if take()[1] != ')': raise AsmError(f'missing ) in {expr!r}')
                v = (a >> 8) & 0xff if name == 'HI' else a & 0xff
            elif name in sym:
                v = sym[name]
            elif strict:
                raise AsmError(f'undefined symbol {name}')
            else:
                v = 0
        else:
            raise AsmError(f'bad expression {expr!r}')
        while peek()[0] == 1:          # Datapoint's >8 suffix
            take(); v = (v >> 8) & 0xff
        return v
    PREC = [('=', '==', '!=', '<>', '<', '>', '<=', '>='), ('|',), ('^',), ('&',), ('<<', '>>'), ('+', '-'),
            ('*', '/', '%')]
    def level(n):
        if n == len(PREC):
            return atom()
        v = level(n + 1)
        while peek()[0] == 2 and peek()[1] in PREC[n]:
            op = take()[1]; w = level(n + 1)
            v = {'|': v | w, '^': v ^ w, '&': v & w, '<<': v << w, '>>': v >> w, '+': v + w, '-': v - w,
                 '*': v * w, '/': v // w if w else 0, '%': v % w if w else 0,
                 '=': int(v == w), '==': int(v == w), '!=': int(v != w), '<>': int(v != w), '<': int(v < w),
                 '>': int(v > w), '<=': int(v <= w), '>=': int(v >= w)}[op]
        return v
    v = level(0)
    if pos[0] != len(toks):
        raise AsmError(f'bad expression {expr!r}')
    return v

def strip_comment(line):
    """Extended dialect: drop a ';' comment that is outside a string."""
    q = False
    for i, c in enumerate(line):
        if c == "'":
            q = not q
        elif c == ';' and not q:
            return line[:i].rstrip()
    return line

def split_fields(line, ext=False):
    """-> (label, instruction, operand, comment) per the field rules of p. 4-1."""
    if ext:
        line = strip_comment(line.rstrip('\n'))
    if not line.strip() or line.startswith('.'):
        return None
    label = ''
    if ext:
        if line[0] not in ' \t':
            m = re.match(r'(\S+)\s*(.*)$', line)
            label, line = m.group(1).rstrip(':'), ' ' + m.group(2)
    elif line[0] != ' ':
        label, _, line = line.partition(' ')
    parts = line.strip().split(None, 1)
    if not parts:
        return (label, '', '', '')
    instr = parts[0].upper()
    rest = parts[1] if len(parts) > 1 else ''
    known = DIRECTIVES + (XDIRECTIVES if ext else ())
    kind = OPS[instr][1] if instr in OPS else ('op' if instr in known else '?')
    if kind == '' or instr == 'TP':
        return (label, instr, '', rest)
    if ext:
        return (label, instr, rest.strip(), '')
    # the operand runs to the first space that is not inside a string
    m = re.match(r"((?:'(?:#.|[^'])*'|[^ '])*)\s*(.*)$", rest)
    return (label, instr, m.group(1), m.group(2))

def split_list(s):
    """Comma-separated items, strings kept whole."""
    return [x.strip() for x in re.findall(r"(?:'(?:#.|[^'])*'|\"[^\"]*\"|[^,])+", s)]

def expand_macros(lines):
    """Extended dialect: collect MACRO ... ENDM definitions and expand their invocations (nested allowed)."""
    macros, out, i, uniq = {}, [], 0, [0]
    while i < len(lines):
        raw = lines[i].rstrip('\n'); i += 1
        f = split_fields(raw, True)
        if f and f[1] == 'MACRO':
            name = f[0].upper()
            params = [p.strip().upper() for p in f[2].split(',') if p.strip()]
            body = []
            while i < len(lines):
                b = lines[i].rstrip('\n'); i += 1
                g = split_fields(b, True)
                if g and g[1] == 'ENDM':
                    break
                body.append(b)
            else:
                raise AsmError(f'macro {name}: no ENDM')
            macros[name] = (params, body)
            out.append(('.' + raw, raw))
            continue
        out.append((raw, raw))
    def expand(src, depth):
        res = []
        for text, orig in src:
            f = split_fields(text, True) if not text.startswith('.') else None
            if f and f[1] in macros:
                if depth > 20: raise AsmError('macros nested too deep')
                params, body = macros[f[1]]
                args = split_list(f[2]) if f[2] else []
                uniq[0] += 1
                sub = []
                if f[0]:
                    sub.append((f[0], orig))
                else:
                    sub.append(('.' + orig, orig))
                for b in body:
                    t = b
                    for k, p in sorted(enumerate(params), key=lambda kp: -len(kp[1])):
                        a = args[k] if k < len(args) else ''
                        t = re.sub(r'\\\{' + p + r'\}', a, t, flags=re.I)
                        t = re.sub(r'\\' + p + r'(?![A-Z0-9_$])', a, t, flags=re.I)
                    t = t.replace('\\@', str(uniq[0]))
                    t = re.sub(r'@([A-Z0-9_$]+)', lambda m: f'Q{uniq[0]}_{m.group(1)}', t, flags=re.I)
                    sub.append((t, '        ' + t.strip()))
                res.extend(expand(sub, depth + 1))
            else:
                res.append((text, orig))
        return res
    return expand(out, 0)

def select_cpu(lines, cpu=None):
    """The instruction set: the 2200's (default) or the 8008's (CPU 8008 on a line of its own, or --cpu 8008)."""
    global OPS
    if cpu is None:
        cpu = '2200'
        for l in lines:
            m = re.match(r'\s+CPU\s+(\S+)', l, re.I)
            if m:
                cpu = m.group(1).upper()
    if cpu not in ('2200', '8008'):
        raise AsmError(f'CPU {cpu}: 2200 or 8008')
    OPS = OPS_8008 if cpu == '8008' else OPS_2200
    return cpu

def assemble(lines, extended=False, cpu=None, x8008=None):
    """x8008: a list that receives (address, Intel-syntax statement) for every byte or instruction (8008 only)."""
    cpu = select_cpu(lines, cpu)
    ext = extended or any((split_fields(l, True) or ('', ''))[1] == 'EXTENDED' for l in lines)
    if ext:
        pairs = expand_macros(lines)
    else:
        pairs = [(l.rstrip('\n'), l.rstrip('\n')) for l in lines]
    sym, out = {}, {}
    listing, asserts = [], []
    ev_any = xevaluate if ext else evaluate
    # pass 1 is repeated until every symbol keeps its value (an EQU may use a symbol defined further on:
    # with two passes alone the code before that EQU would use its first, wrong value); pass 2 then
    # rejects any EQU whose value still changes (a phase error)
    prev, rounds, passes = None, 0, []
    def passes_gen():
        nonlocal prev, rounds
        while True:
            yield 1
            rounds += 1
            snap = dict(sym)
            if snap == prev or rounds >= 8:
                break
            prev = snap
        yield 2
    for pas in passes_gen():
        loc, repeat = 0, 0
        defined = set()
        pending_rp = 0
        i = 0
        while i < len(pairs):
            raw, shown = pairs[i]; i += 1
            f = split_fields(raw, ext)
            if f is None:
                if pas == 2: listing.append((None, b'', shown))
                continue
            label, instr, operand, _ = f
            if ext:
                label = label.upper()
            if instr in ('EXTENDED', 'CPU'):
                if pas == 2: listing.append((None, b'', shown))
                continue
            times = pending_rp or 1; pending_rp = 0
            for _ in range(times):
                start = loc; code = b''
                if label:
                    if not (XLABEL if ext else LABEL).match(label):
                        raise AsmError(f'line {i}: illegal label {label!r}')
                    if instr != 'EQU':
                        if label in defined: raise AsmError(f'line {i}: label {label} defined twice (D flag)')
                        defined.add(label)
                        sym[label] = loc
                ev = lambda e: ev_any(e, sym, loc, pas == 2)
                try:
                    if instr == 'EQU':
                        v = ev(operand)
                        if pas == 2 and label in sym and sym[label] != v:
                            raise AsmError(f'line {i}: phase error: {label} = {v:#x}, earlier {sym[label]:#x}')
                        sym[label] = v
                    elif instr in ('SET', 'ORG'):
                        loc = ev(operand); start = loc
                    elif instr == 'SK' or instr == 'DS':
                        loc += ev(operand)
                    elif instr == 'TP':
                        loc = (loc + 255) & ~255
                    elif instr == 'ALIGN':
                        n = ev(operand); loc = (loc + n - 1) // n * n
                    elif instr == 'ASSERT':
                        items = split_list(operand)
                        if pas == 2 and not ev(items[0]):
                            msg = items[1].strip('"') if len(items) > 1 else items[0]
                            raise AsmError(f'line {i}: ASSERT failed: {msg}')
                    elif instr == 'RP':
                        pending_rp = ev(operand)
                    elif instr == 'END':
                        i = len(pairs)
                    elif instr in ('DC', 'DB'):
                        items = split_list(operand) if ext else re.findall(r"'(?:#.|[^'])*'|[^,]+", operand)
                        for it in items:
                            if it.startswith("'") and it.endswith("'") and len(it) > 2:
                                code += bytes(ord(c) & 0x7f for c in re.sub(r'#(.)', r'\1', it[1:-1]))
                            else:
                                code += bytes([ev(it) & 0xff])
                    elif instr in ('DA', 'DW'):
                        for it in (split_list(operand) if ext else [operand]):
                            v = ev(it); code += bytes([v & 0xff, (v >> 8) & 0xff])
                    elif instr in ('HL', 'DE'):
                        v = ev(operand)
                        lo, hi = ((0o066, 0o056) if instr == 'HL' else (0o046, 0o036))
                        code = bytes([lo, v & 0xff, hi, (v >> 8) & 0xff])
                    elif instr == 'EX' and cpu == '8008':
                        raise AsmError('EX is a Datapoint 2200 instruction, not an 8008 one')
                    elif instr == 'EX':
                        name = operand.upper()
                        code = bytes([EXC[name] if name in EXC else 0o121 + 2 * (ev(operand) - 1)])
                    elif instr in OPS:
                        op, kind = OPS[instr]
                        if kind == 'imm':
                            v = ev(operand)
                            if ext and pas == 2 and not -128 <= v <= 255:
                                raise AsmError(f'line {i}: immediate {v} out of range')
                            code = bytes([op, v & 0xff])
                        elif kind == 'addr':
                            v = ev(operand)
                            if ext and pas == 2 and not 0 <= v <= 0x3fff:
                                raise AsmError(f'line {i}: address {v:#x} out of range')
                            code = bytes([op, v & 0xff, (v >> 8) & 0xff])
                        elif kind == 'rst':
                            v = ev(operand)
                            if pas == 2 and not 0 <= v <= 7: raise AsmError(f'line {i}: RST {v}: 0-7')
                            code = bytes([op | (v & 7) << 3])
                        elif kind == 'inp':
                            v = ev(operand)
                            if pas == 2 and not 0 <= v <= 7: raise AsmError(f'line {i}: INP {v}: 0-7')
                            code = bytes([op | (v & 7) << 1])
                        elif kind == 'out':
                            v = ev(operand)
                            if pas == 2 and not 8 <= v <= 31: raise AsmError(f'line {i}: OUT {v}: 8-31')
                            code = bytes([op | (v & 31) << 1])
                        else: code = bytes([op])
                        if pas == 2 and x8008 is not None:
                            if instr == 'REI':
                                x8008.append((loc, f'DEF {code[0]:o}B'))
                            else:
                                mn = INTEL.get(instr, instr)
                                if kind in ('imm', 'rst', 'inp', 'out'):
                                    mn += f' {code[1]:o}B' if kind == 'imm' else f' {ev(operand)}'
                                elif kind == 'addr':
                                    mn += f' {v & 0x3fff:o}B'
                                x8008.append((loc, mn))
                    elif instr:
                        raise AsmError(f'line {i}: unknown instruction {instr} (I flag)')
                except AsmError as e:
                    if str(e).startswith('line '): raise
                    raise AsmError(f'line {i} ({shown.strip()}): {e}')
                if pas == 2 and x8008 is not None and instr not in OPS:
                    for k, b in enumerate(code):
                        x8008.append((loc + k, f'DEF {b:o}B'))
                if pas == 2:
                    for k, b in enumerate(code):
                        a = (loc + k) & 0x3fff
                        if a in out: raise AsmError(f'line {i}: address {a:04x} assembled twice')
                        out[a] = b
                    listing.append((start if (code or label or instr in ('SET', 'ORG')) else None, code, shown))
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
    ap.add_argument('src'); ap.add_argument('-o'); ap.add_argument('--list'); ap.add_argument('--sym')
    ap.add_argument('--extended', action='store_true')
    ap.add_argument('--cpu', choices=('2200', '8008'))
    ap.add_argument('--x8008', help='8008: write the program in the MCS-8 manual\'s syntax (for asm8008)')
    a = ap.parse_args()
    lines = open(a.src, encoding='ascii').readlines()
    xs = [] if a.x8008 else None
    out, sym, listing = assemble(lines, a.extended, a.cpu, xs)
    if xs is not None:
        if OPS is not OPS_8008: raise AsmError('--x8008 needs CPU 8008')
        with open(a.x8008, 'w') as f:
            nxt = 0
            for adr, st in sorted(xs):
                if adr != nxt: f.write(f'       ORG {adr:o}B\n')
                f.write(f'       {st}\n')
                nxt = adr + (3 if st.split()[0] in ('JMP', 'CAL') or re.match(r'[JC][TF][CZSP]$', st.split()[0]) else
                             2 if st.split()[0].endswith('I') and st.split()[0] not in ('RLC',) and len(st.split()) > 1 else 1)
            f.write('       END\n')
    ext = a.extended or any((split_fields(l, True) or ('', ''))[1] == 'EXTENDED' for l in lines)
    if a.o:
        img = bytearray(0x4000)
        for k, v in out.items(): img[k] = v
        open(a.o, 'wb').write(img)
        open(a.o + '.map', 'w').write(' '.join(f'{lo:04x}-{hi:04x}' for lo, hi in ranges(out)) + '\n')
    if a.list:
        with open(a.list, 'w') as f:
            for start, code, raw in listing:
                if ext:
                    addr = f'{start:04X}' if start is not None else '    '
                    f.write(f"{addr} {' '.join(f'{b:02X}' for b in code[:3]):<8s} {raw}\n")
                    for k in range(3, len(code), 3):
                        f.write(f"{start + k:04X} {' '.join(f'{b:02X}' for b in code[k:k + 3]):<8s}\n")
                else:
                    addr = f'{start:06o}' if start is not None else '      '
                    f.write(f"{addr} {' '.join(f'{b:03o}' for b in code[:3]):<11s} {raw}\n")
    if a.sym:
        with open(a.sym, 'w') as f:
            for k in sorted(sym):
                if not k.startswith('Q') or '_' not in k:
                    f.write(f'{k} {sym[k] & 0xffff:04X}\n')
    print(f'{len(out)} bytes in {len(ranges(out))} ranges, {len(sym)} symbols')

if __name__ == '__main__':
    main()
