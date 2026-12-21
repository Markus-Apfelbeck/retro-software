#!/usr/bin/env python3
"""asm6309.py: a two-pass assembler and cycle counter for the Motorola MC6809 and the Hitachi HD6309.

The opcodes, instruction lengths and cycle counts stand in opcodes.tsv beside this file; README.md says from which
documents they come and where the documents disagree. The assembler itself knows only the addressing modes.

Source format
  A line is  [label[:]] [mnemonic [operand]] [; comment].  A label starts in column 1; a line that starts with * or ;
  is a comment. Labels are case-sensitive, mnemonics and registers are not. A label that starts with a full stop is
  local to the last label without one.
Operands (n is an expression)
  #n                      immediate
  n   <n   >n             direct if n lies in the page SETDP names and is already known, else extended; < and > force
  ,R  n,R  A,R (B D E F W)  ,R+  ,R++  ,-R  ,--R  n,PCR  ,W  n,W  ,W++  ,--W   and [..] around the indirect forms
  R,R                     TFR, EXG and the 6309's register-to-register instructions
  R+,R+  R-,R-  R+,R  R,R+   TFM
  R,R,...                 PSHS, PULS, PSHU, PULU
  #n,ea                   OIM, AIM, EIM, TIM
  R.n,<ea.k               BAND ... STBT: register bit n, bit k of a direct-page cell
Expressions: decimal, $hex, %binary, 'c, labels, * (this address), ( ), unary - ~ < (low byte) > (high byte), and the
  binary operators of C with C's precedence.
Directives
  ORG n   name EQU n   name SET n   RMB n   FCB n,...   FDB n,...   FCC "text"   ALIGN n   SETDP n   INCLUDE "file"
  CPU 6809|6309           the 6309's own instructions are errors under CPU 6809
  PREFIX name             the labels that follow are defined as name_label; a reference tries name_label, then label.
                          So one file can be included once for each colour. PREFIX alone ends it
  IF n / ELSE / ENDIF     conditional assembly
  name MACRO / ENDM       \\1 .. \\9 are the arguments, \\@ a number unique to the call
  ERROR "text"            stops the assembly
Cycle counting
  ;@ name [xN]            starts the fragment `name`; the lines that follow count N times each (default 1)
  ;@ xN                   changes the factor inside the fragment; N may be a decimal fraction (a mean count)
  ;@ end
  --cycles prints, per fragment, the bytes and the clocks as MC6809 (= the HD6309 in emulation mode) and as HD6309 in
  native mode. A conditional short branch costs the same taken or not; a long one counts as taken.

usage: asm6309.py SOURCE.asm [-o image.bin] [-l listing.txt] [-s symbols.txt] [-D name=value] [-I dir] [--cycles]
The image runs from the lowest to the highest address written; gaps are filled with $FF.
"""
import argparse
import os
import re
import sys

REGS = {'D': 0, 'X': 1, 'Y': 2, 'U': 3, 'S': 4, 'PC': 5, 'W': 6, 'V': 7, 'A': 8, 'B': 9, 'CC': 10, 'DP': 11,
        '0': 12, 'E': 14, 'F': 15}
REGS_6809 = {'D', 'X', 'Y', 'U', 'S', 'PC', 'A', 'B', 'CC', 'DP'}
STACK_BITS = {'CC': 0x01, 'A': 0x02, 'B': 0x04, 'D': 0x06, 'DP': 0x08, 'X': 0x10, 'Y': 0x20, 'U': 0x40, 'S': 0x40,
              'PC': 0x80}
INDEX_REGS = {'X': 0x00, 'Y': 0x20, 'U': 0x40, 'S': 0x60}
# Accumulator offsets: post-byte bits, extra clocks (6809 or emulation, native).
ACC_OFFSETS = {'A': (0x06, 1, 1), 'B': (0x05, 1, 1), 'D': (0x0B, 4, 2), 'E': (0x07, 1, 1), 'F': (0x0A, 1, 1),
               'W': (0x0E, 4, 1)}
AUTO = {'+': (0x00, 2, 1), '++': (0x01, 3, 2), '-': (0x02, 2, 1), '--': (0x03, 3, 2)}
SYNONYMS = {'LSL': 'ASL', 'LSLA': 'ASLA', 'LSLB': 'ASLB', 'LSLD': 'ASLD', 'BHS': 'BCC', 'BLO': 'BCS',
            'LBHS': 'LBCC', 'LBLO': 'LBCS'}


class AsmError(Exception):
    pass


def load_opcodes(path):
    """mnemonic -> {mode: (opcode bytes, cpu, clocks as 6809, clocks native)}"""
    table = {}
    with open(path, encoding='ascii') as f:
        for line in f:
            if line.startswith('#') or not line.strip():
                continue
            op, mnem, mode, cpu, _length, emul, native, _note = line.rstrip('\n').split('\t')
            mnem = SYNONYMS.get(mnem, mnem)
            table.setdefault(mnem, {})[mode] = (bytes.fromhex(op), int(cpu), int(emul), int(native))
    return table


# ---- expressions ----------------------------------------------------------------------------------------------------

TOKEN = re.compile(r"\s*(?:(\$[0-9A-Fa-f]+|%[01]+|\d+|'.)|([A-Za-z_.][\w.]*)|(<<|>>|<=|>=|==|!=|&&|\|\||[-+*/%&|^~!()<>]))")
PRECEDENCE = [('||',), ('&&',), ('|',), ('^',), ('&',), ('==', '!='), ('<', '>', '<=', '>='), ('<<', '>>'),
              ('+', '-'), ('*', '/', '%')]
BINARY = {'||': lambda a, b: int(bool(a or b)), '&&': lambda a, b: int(bool(a and b)), '|': lambda a, b: a | b,
          '^': lambda a, b: a ^ b, '&': lambda a, b: a & b, '==': lambda a, b: int(a == b),
          '!=': lambda a, b: int(a != b), '<': lambda a, b: int(a < b), '>': lambda a, b: int(a > b),
          '<=': lambda a, b: int(a <= b), '>=': lambda a, b: int(a >= b), '<<': lambda a, b: a << b,
          '>>': lambda a, b: a >> b, '+': lambda a, b: a + b, '-': lambda a, b: a - b, '*': lambda a, b: a * b,
          '/': lambda a, b: a // b, '%': lambda a, b: a % b}


class Expression:
    """Recursive descent over one expression. `known` turns False when it meets a symbol not yet defined."""

    def __init__(self, text, lookup, here):
        self.tokens, pos = [], 0
        text = text.strip()
        while pos < len(text):
            m = TOKEN.match(text, pos)
            if not m or m.end() == pos:
                raise AsmError(f'bad expression: {text}')
            self.tokens.append(m.groups())
            pos = m.end()
        self.lookup, self.here, self.pos, self.known, self.text = lookup, here, 0, True, text

    def value(self):
        if not self.tokens:
            raise AsmError('missing expression')
        v = self.binary(0)
        if self.pos != len(self.tokens):
            raise AsmError(f'bad expression: {self.text}')
        return v

    def operator(self):
        return self.tokens[self.pos][2] if self.pos < len(self.tokens) else None

    def binary(self, level):
        if level == len(PRECEDENCE):
            return self.unary()
        v = self.binary(level + 1)
        while self.operator() in PRECEDENCE[level]:
            op = self.operator()
            self.pos += 1
            right = self.binary(level + 1)
            if op in '/%' and right == 0:
                if self.known:
                    raise AsmError('division by zero')
                right = 1
            v = BINARY[op](v, right)
        return v

    def unary(self):
        if self.pos >= len(self.tokens):
            raise AsmError(f'bad expression: {self.text}')
        number, name, op = self.tokens[self.pos]
        self.pos += 1
        if number is not None:
            return {'$': lambda: int(number[1:], 16), '%': lambda: int(number[1:], 2),
                    "'": lambda: ord(number[1])}.get(number[0], lambda: int(number))()
        if name is not None:
            v = self.lookup(name)
            if v is None:
                self.known = False
                return 0
            return v
        if op == '*':
            return self.here
        if op == '(':
            v = self.binary(0)
            if self.operator() != ')':
                raise AsmError(f'missing ) in {self.text}')
            self.pos += 1
            return v
        unary = {'-': lambda v: -v, '+': lambda v: v, '~': lambda v: ~v, '!': lambda v: int(not v),
                 '<': lambda v: v & 0xFF, '>': lambda v: v >> 8 & 0xFF}
        if op in unary:
            return unary[op](self.unary())
        raise AsmError(f'bad expression: {self.text}')


def split_commas(text):
    """Splits at the commas that stand outside quotes, brackets and character constants."""
    parts, depth, quote, start, i = [], 0, None, 0, 0
    while i < len(text):
        c = text[i]
        if quote:
            quote = None if c == quote else quote
        elif c == '"':
            quote = c
        elif c == "'":
            i += 1
        elif c in '([':
            depth += 1
        elif c in ')]':
            depth -= 1
        elif c == ',' and depth == 0:
            parts.append(text[start:i])
            start = i + 1
        i += 1
    parts.append(text[start:])
    return [p.strip() for p in parts]


def strip_comment(line):
    """The line without its comment. A semicolon in a string or a character constant does not start one."""
    quote, i = None, 0
    while i < len(line):
        c = line[i]
        if quote:
            quote = None if c == quote else quote
        elif c == '"':
            quote = c
        elif c == "'":
            i += 1
        elif c == ';':
            return line[:i]
        i += 1
    return line


# ---- the assembler --------------------------------------------------------------------------------------------------

class Assembler:
    def __init__(self, opcodes, include_dirs=(), defines=None):
        self.ops, self.include_dirs, self.defines = opcodes, list(include_dirs), dict(defines or {})
        self.symbols, self.settable = {}, set()
        self.valued = set()             # names given a value by EQU, SET or -D; the others are labels
        self.forced = {}            # statement number -> True where pass 1 could not tell the operand's size

    def assemble(self, path):
        for self.pass_no in (1, 2):
            self.pc, self.dp, self.cpu, self.scope, self.prefix = 0, None, 6309, '', ''
            self.memory, self.listing, self.fragments, self.fragment = {}, [], [], None
            self.conditions, self.macros, self.defining, self.calls, self.statement = [], {}, None, 0, 0
            if self.pass_no == 1:
                self.symbols.update(self.defines)
            self.run_file(path)
            if self.conditions:
                raise AsmError(f'{path}: IF without ENDIF')
            if self.defining:
                raise AsmError(f'{path}: MACRO without ENDM')
        return self

    def run_file(self, path):
        with open(path, encoding='utf-8') as f:
            lines = f.read().splitlines()
        self.include_dirs.append(os.path.dirname(os.path.abspath(path)))
        for number, line in enumerate(lines, 1):
            self.run_line(line, f'{path}:{number}')
        self.include_dirs.pop()

    def run_line(self, line, where):
        try:
            self.line(line, where)
        except AsmError as e:
            text = str(e)
            raise AsmError(text if re.match(r'\S+:\d+: ', text) else f'{where}: {text}') from None

    def line(self, line, where):
        if self.defining:
            if re.match(r'\s+ENDM\b', line, re.I):
                self.defining = None
            else:
                self.macros[self.defining].append(line)
            return
        text = strip_comment(line).rstrip()
        if line.startswith('*'):
            text = ''
        m = re.match(r'([A-Za-z_.][\w.]*)?:?(?:\s+(\S+)(?:\s+(.*))?)?$', text)
        if text.strip() and not m:
            if not all(self.conditions):    # a macro's body in a part left out
                return
            raise AsmError(f'cannot read: {text}')
        label, mnem, operand = m.groups() if m and text.strip() else (None, None, None)
        mnem, operand = (mnem or '').upper(), (operand or '').strip()

        if mnem in ('IF', 'ELSE', 'ENDIF'):
            return self.condition(mnem, operand)
        if not all(self.conditions):
            return
        if mnem == 'MACRO':
            self.defining = label.upper()
            self.macros[self.defining] = []
            return

        self.statement += 1
        start, clocks = self.pc, None
        if label and mnem not in ('EQU', 'SET'):
            self.define(label, self.pc)
        if mnem in self.macros:
            self.listing.append((where, start, b'', None, line))
            return self.expand(mnem, operand, where)
        if mnem in ('EQU', 'SET'):
            v, _ = self.expr(operand)
            self.define(label, v, mnem == 'SET')
            if operand.strip() != '*':
                self.valued.add(f'{self.prefix}_{label}' if self.prefix else label)
        elif mnem == 'INCLUDE':
            return self.include(operand)
        elif mnem and hasattr(self, 'do_' + mnem.lower()):
            getattr(self, 'do_' + mnem.lower())(operand)
        elif mnem:
            clocks = self.instruction(SYNONYMS.get(mnem, mnem), operand)
        code = bytes(self.memory.get(a, 0) for a in range(start, self.pc)) if self.pc - start <= 4096 else b''
        self.listing.append((where, start, code, clocks, line))
        if self.fragment and clocks:
            f, weight = self.fragment
            f['bytes'] += self.pc - start
            f['emul'] += weight * clocks[0]
            f['native'] += weight * clocks[1]
        self.count_marker(line)

    def condition(self, mnem, operand):
        if mnem == 'IF':
            active = all(self.conditions)
            v, known = self.expr(operand) if active else (0, True)
            if not known:
                raise AsmError('IF needs symbols defined above it')
            self.conditions.append(bool(v))
        elif not self.conditions:
            raise AsmError(f'{mnem} without IF')
        elif mnem == 'ELSE':
            self.conditions[-1] = not self.conditions[-1]
        else:
            self.conditions.pop()

    def expand(self, name, operand, where):
        args = split_commas(operand) if operand else []
        self.calls += 1
        call = str(self.calls)
        for body_line in self.macros[name]:
            text = re.sub(r'\\([1-9@])', lambda m: call if m[1] == '@' else
                          (args[int(m[1]) - 1] if int(m[1]) <= len(args) else ''), body_line)
            self.run_line(text, where)

    def count_marker(self, line):
        m = re.search(r';@\s*(.*?)\s*$', line)
        if not m:
            return
        words = m[1].split()
        if words == ['end']:
            self.fragment = None
            return
        weight = 1.0
        if words and re.fullmatch(r'x[\d.]+', words[-1]):
            weight = float(words.pop()[1:])
        if words:
            self.fragments.append({'name': ' '.join(words), 'bytes': 0, 'emul': 0.0, 'native': 0.0})
            self.fragment = [self.fragments[-1], weight]
        elif self.fragment:
            self.fragment[1] = weight
        else:
            raise AsmError(';@ xN outside a fragment')

    # symbols and expressions

    def full_name(self, name):
        return self.scope + name if name.startswith('.') else name

    def define(self, name, value, again=False):
        if name is None:
            raise AsmError('label missing')
        if self.prefix and not name.startswith('.'):
            name = f'{self.prefix}_{name}'
        if not name.startswith('.') and not again:
            self.scope = name
        name = self.full_name(name)
        if again:
            self.settable.add(name)
        elif self.pass_no == 1 and name in self.symbols:
            raise AsmError(f'{name} is defined twice')
        elif self.pass_no == 2 and self.symbols[name] != value and name not in self.settable:
            raise AsmError(f'{name} moved between the passes: ${self.symbols[name]:04X}, ${value:04X}')
        self.symbols[name] = value

    def expr(self, text):
        e = Expression(text, self.lookup, self.pc)
        v = e.value()
        if self.pass_no == 2 and not e.known:
            raise AsmError(f'undefined symbol in {text}')
        return v, e.known

    def lookup(self, name):
        if self.prefix and not name.startswith('.'):
            v = self.symbols.get(f'{self.prefix}_{name}')
            if v is not None:
                return v
        return self.symbols.get(self.full_name(name))

    # output

    def emit(self, data):
        for b in data:
            if self.pc > 0xFFFF:
                raise AsmError('beyond $FFFF')
            if self.pass_no == 2 and self.pc in self.memory:
                raise AsmError(f'${self.pc:04X} is written twice')
            self.memory[self.pc] = b
            self.pc += 1

    def byte(self, v):
        if self.pass_no == 2 and not -128 <= v <= 255:
            raise AsmError(f'{v} does not fit a byte')
        return bytes([v & 0xFF])

    @staticmethod
    def word(v):
        return bytes([v >> 8 & 0xFF, v & 0xFF])

    # directives

    def do_org(self, operand):
        self.pc, known = self.expr(operand)
        if not known:
            raise AsmError('ORG needs symbols defined above it')

    def do_rmb(self, operand):
        n, known = self.expr(operand)
        if not known:
            raise AsmError('RMB needs symbols defined above it')
        self.pc += n

    def do_align(self, operand):
        n, _ = self.expr(operand)
        self.pc = (self.pc + n - 1) // n * n

    def do_fcb(self, operand):
        for part in split_commas(operand):
            self.emit(self.byte(self.expr(part)[0]))

    def do_fdb(self, operand):
        for part in split_commas(operand):
            self.emit(self.word(self.expr(part)[0]))

    def do_fcc(self, operand):
        if len(operand) < 2 or operand[0] != operand[-1]:
            raise AsmError('FCC needs a quoted text')
        self.emit(operand[1:-1].encode('latin-1'))

    def do_setdp(self, operand):
        self.dp = self.expr(operand)[0]

    def do_cpu(self, operand):
        if operand not in ('6809', '6309'):
            raise AsmError('CPU is 6809 or 6309')
        self.cpu = int(operand)

    def do_prefix(self, operand):
        self.prefix = operand

    def do_error(self, operand):
        raise AsmError(operand.strip('"'))

    def include(self, operand):
        name = operand.strip('"')
        for d in reversed(self.include_dirs):
            path = os.path.join(d, name)
            if os.path.exists(path):
                return self.run_file(path)
        raise AsmError(f'cannot find {name}')

    # instructions: each returns its clocks (as MC6809 or emulation mode, native mode)

    def instruction(self, mnem, operand):
        base = mnem if mnem in self.ops else None
        if mnem == 'TFM':
            return self.tfm(operand)
        if not base:
            raise AsmError(f'unknown instruction {mnem}')
        modes = self.ops[base]
        if 'inh' in modes:
            if operand:
                raise AsmError(f'{mnem} takes no operand')
            return self.put(modes['inh'], b'')
        if 'rel' in modes:
            return self.relative(modes['rel'], operand)
        if 'reg' in modes:
            return self.put(modes['reg'], self.register_pair(operand))
        if 'stk' in modes:
            return self.stack(modes['stk'], mnem, operand)
        if 'bit' in modes:
            return self.bit(modes['bit'], operand)
        if 'idir' in modes:
            mask, ea = self.memory_mask(operand)
            return self.effective(modes, 'i', ea, mask)
        if operand.startswith('#'):
            if 'imm' not in modes:
                raise AsmError(f'{mnem} has no immediate mode')
            return self.immediate(modes['imm'], mnem, operand[1:])
        return self.effective(modes, '', operand, b'')

    def put(self, entry, tail, extra=(0, 0)):
        opcode, cpu, emul, native = entry
        if cpu == 6309 and self.cpu == 6809:
            raise AsmError('an HD6309 instruction under CPU 6809')
        self.emit(opcode + tail)
        return emul + extra[0], native + extra[1]

    def immediate(self, entry, mnem, text):
        v, _ = self.expr(text)
        length = 4 if mnem == 'LDQ' else 2 if mnem[-1] in 'DWXYUS' and mnem not in ('LDMD', 'BITMD') or mnem == 'DIVQ' else 1
        if mnem == 'DIVD':
            length = 1
        if length == 1:
            return self.put(entry, self.byte(v))
        if self.pass_no == 2 and not -(1 << 8 * length - 1) <= v < 1 << 8 * length:
            raise AsmError(f'{v} does not fit {length} bytes')
        return self.put(entry, (v & (1 << 8 * length) - 1).to_bytes(length, 'big'))

    def relative(self, entry, operand):
        target, known = self.expr(operand)
        opcode = entry[0]
        wide = opcode in (b'\x16', b'\x17') or len(opcode) == 2
        offset = target - (self.pc + len(opcode) + (2 if wide else 1))
        if self.pass_no == 1 and not known:
            offset = 0
        if wide:
            taken = 1 if len(opcode) == 2 and opcode != b'\x10\x21' else 0
            return self.put(entry, self.word(offset), (taken, 0))
        if self.pass_no == 2 and not -128 <= offset <= 127:
            raise AsmError(f'branch out of range by {offset - 127 if offset > 0 else -128 - offset}')
        return self.put(entry, bytes([offset & 0xFF]))

    def register(self, name):
        name = name.strip().upper()
        if name not in REGS:
            raise AsmError(f'no register {name}')
        if self.cpu == 6809 and name not in REGS_6809:
            raise AsmError(f'the MC6809 has no register {name}')
        return REGS[name]

    def register_pair(self, operand):
        parts = split_commas(operand)
        if len(parts) != 2:
            raise AsmError('two registers expected')
        a, b = (self.register(p) for p in parts)
        if (a & 8) != (b & 8) and 12 not in (a, b):
            raise AsmError(f'{operand}: registers of different sizes')
        return bytes([a << 4 | b])

    def stack(self, entry, mnem, operand):
        mask, count = 0, 0
        if operand.startswith('#'):
            mask = self.expr(operand[1:])[0]
        else:
            for name in split_commas(operand):
                name = name.upper()
                if name not in STACK_BITS or name == mnem[-1]:
                    raise AsmError(f'{mnem} cannot take {name}')
                if mask & STACK_BITS[name]:
                    raise AsmError(f'{name} is given twice')
                mask |= STACK_BITS[name]
        count = sum((mask >> i & 1) * (1 if i < 4 else 2) for i in range(8))
        return self.put(entry, bytes([mask]), (count, count))

    def tfm(self, operand):
        m = re.fullmatch(r'\s*(\w+)\s*([+-]?)\s*,\s*(\w+)\s*([+-]?)\s*', operand)
        form = m and {'++': 'TFM++', '--': 'TFM--', '+': 'TFM+0'}.get(m[2] + m[4])
        if m and m[2] == '' and m[4] == '+':
            form = 'TFM0+'
        if not form:
            raise AsmError('TFM takes r+,r+  r-,r-  r+,r  or  r,r+')
        a, b = self.register(m[1]), self.register(m[3])
        if a > 4 or b > 4:
            raise AsmError('TFM moves through D, X, Y, U and S only')
        return self.put(self.ops[form]['tfm'], bytes([a << 4 | b]))     # the 3 clocks a byte are the caller's to count

    def bit(self, entry, operand):
        m = re.fullmatch(r'\s*(CC|A|B)\.([0-7])\s*,\s*<?(.+)\.([0-7])\s*', operand, re.I)
        if not m:
            raise AsmError('expected R.n,<address.k')
        register = {'CC': 0, 'A': 1, 'B': 2}[m[1].upper()]
        address, _ = self.expr(m[3])
        return self.put(entry, bytes([register << 6 | int(m[4]) << 3 | int(m[2]), address & 0xFF]))

    def memory_mask(self, operand):
        parts = split_commas(operand)
        if len(parts) < 2 or not parts[0].startswith('#'):
            raise AsmError('expected #mask,address')
        return self.byte(self.expr(parts[0][1:])[0]), ','.join(parts[1:])

    def effective(self, modes, prefix, ea, head):
        """Direct, extended or indexed, whichever the operand asks for; `head` is the mask of OIM and its kin."""
        if ea.startswith('[') or len(split_commas(ea)) == 2:
            if prefix + 'idx' not in modes:
                raise AsmError('no indexed mode')
            entry = modes[prefix + 'idx']
            post, clocks, native = self.indexed(ea, self.pc + len(entry[0]) + len(head))
            return self.put(entry, head + post, (clocks, native))
        direct, extended = modes.get(prefix + 'dir'), modes.get(prefix + 'ext')
        if not extended:
            raise AsmError('this instruction needs an indexed operand')
        if ea.startswith('<'):
            return self.put(direct, head + self.word(self.expr(ea[1:])[0])[1:])
        force = ea.startswith('>')
        v, known = self.expr(ea[1:] if force else ea)
        if self.pass_no == 1:
            self.forced[self.statement] = force or not known
        if not self.forced[self.statement] and self.dp is not None and v >> 8 == self.dp:
            return self.put(direct, head + bytes([v & 0xFF]))
        return self.put(extended, head + self.word(v))

    def indexed(self, ea, at):
        """The post-byte (it stands at `at`) with its offset, and the extra clocks (as MC6809, native)."""
        indirect = ea.startswith('[')
        if indirect:
            if not ea.endswith(']'):
                raise AsmError('missing ]')
            ea = ea[1:-1]
        parts = split_commas(ea)
        if len(parts) == 1:
            if not indirect:
                raise AsmError('bad operand')
            return b'\x9f' + self.word(self.expr(parts[0])[0]), 5, 4
        offset, reg = parts[0], parts[1].upper().replace(' ', '')
        m = re.fullmatch(r'(-{0,2})(X|Y|U|S|W|PCR|PC)(\+{0,2})', reg)
        if not m or m[1] and m[3]:
            raise AsmError(f'bad index register {reg}')
        step, name = m[1] or m[3], m[2]
        if name == 'W':
            return self.indexed_w(offset, step, indirect, bool(m[1]))
        if step:
            if offset or name.startswith('PC'):
                raise AsmError('no offset beside an increment')
            if indirect and len(step) == 1:
                raise AsmError('indirect needs the step of two')
            code, clocks, native = AUTO[step]
            base = 0x80 | INDEX_REGS[name] | code
            return (bytes([base | 0x10]), 6, 5) if indirect else (bytes([base]), clocks, native)
        if name.startswith('PC'):
            return self.indexed_pc(offset, indirect, at)
        base = 0x80 | INDEX_REGS[name] | (0x10 if indirect else 0)
        if offset.upper() in ACC_OFFSETS:
            code, clocks, native = ACC_OFFSETS[offset.upper()]
            if offset.upper() in 'EFW' and self.cpu == 6809:
                raise AsmError('an HD6309 index mode under CPU 6809')
            return bytes([base | code]), clocks + 3 * indirect, native + 3 * indirect
        wide = offset.startswith('>')
        v, known = self.expr(offset[1:] if wide else offset) if offset else (0, True)
        if self.pass_no == 1:
            self.forced[self.statement] = wide or not known
        if self.forced[self.statement]:
            size = 2
        elif v == 0:
            size = 0
        elif -16 <= v <= 15 and not indirect:
            return bytes([INDEX_REGS[name] | v & 0x1F]), 1, 1
        else:
            size = 1 if -128 <= v <= 127 else 2
        tail = [b'', bytes([v & 0xFF]), self.word(v)][size]
        clocks, native = [(0, 0), (1, 1), (4, 3)][size]
        if indirect:
            clocks, native = [(3, 3), (4, 4), (7, 6)][size]
        return bytes([base | [0x04, 0x08, 0x09][size]]) + tail, clocks, native

    def indexed_pc(self, offset, indirect, at):
        """label,PCR takes the 16-bit offset, so that its size never depends on a label still to come; <label,PCR 8."""
        short = offset.startswith('<')
        target, known = self.expr(offset[1:] if short else offset)
        distance = target - (at + (2 if short else 3)) if known else 0
        base = 0x9C if indirect else 0x8C
        if short:
            if self.pass_no == 2 and not -128 <= distance <= 127:
                raise AsmError('the 8-bit PC offset is out of range')
            return bytes([base, distance & 0xFF]), 4 if indirect else 1, 4 if indirect else 1
        return bytes([base + 1]) + self.word(distance), 8 if indirect else 5, 6 if indirect else 3

    def indexed_w(self, offset, step, indirect, before):
        if self.cpu == 6809:
            raise AsmError('an HD6309 index mode under CPU 6809')
        if step:
            if offset or len(step) != 2:
                raise AsmError('W steps by two and takes no offset beside the step')
            code = {(False, False): 0xCF, (True, False): 0xEF, (False, True): 0xD0, (True, True): 0xF0}[before, indirect]
            return bytes([code]), 4 if indirect else 3, 4 if indirect else 1
        if not offset:
            return (b'\x90', 3, 3) if indirect else (b'\x8f', 0, 0)
        v, _ = self.expr(offset)
        return (b'\xb0' if indirect else b'\xaf') + self.word(v), 5, 5 if indirect else 2


def fragment_report(asm):
    lines = [f'{"fragment":44} {"bytes":>5} {"6809":>8} {"native":>8} {"ratio":>6}']
    for f in asm.fragments:
        lines.append(f'{f["name"]:44} {f["bytes"]:5} {f["emul"]:8.1f} {f["native"]:8.1f} '
                     f'{f["native"] / f["emul"] if f["emul"] else 0:6.2f}')
    return '\n'.join(lines)


def main():
    ap = argparse.ArgumentParser(description='MC6809 and HD6309 assembler and cycle counter')
    ap.add_argument('source')
    ap.add_argument('-o', '--output')
    ap.add_argument('-l', '--listing')
    ap.add_argument('-s', '--symbols')
    ap.add_argument('-D', '--define', action='append', default=[], metavar='NAME=VALUE')
    ap.add_argument('-I', '--include', action='append', default=[])
    ap.add_argument('--cycles', action='store_true')
    args = ap.parse_args()
    defines = {}
    for d in args.define:
        name, _, value = d.partition('=')
        defines[name] = int(value.replace('$', '0x') or '1', 0)
    opcodes = load_opcodes(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'opcodes.tsv'))
    try:
        asm = Assembler(opcodes, args.include, defines).assemble(args.source)
    except (AsmError, OSError) as e:
        sys.exit(f'asm6309: {e}')
    if args.output:
        low, high = min(asm.memory), max(asm.memory)
        with open(args.output, 'wb') as f:
            f.write(bytes(asm.memory.get(a, 0xFF) for a in range(low, high + 1)))
    if args.listing:
        with open(args.listing, 'w', encoding='utf-8') as f:
            for _where, addr, code, clocks, line in asm.listing:
                c = f'{clocks[0]:3}/{clocks[1]:<3}' if clocks else '       '
                f.write(f'{addr:04X} {code[:6].hex().upper():12} {c} {line}\n')
    if args.symbols:
        with open(args.symbols, 'w', encoding='utf-8') as f:
            for name, v in sorted(asm.symbols.items(), key=lambda s: (s[1], s[0])):
                f.write(f'{v & 0xFFFF:04X} {name}{" =" if name in asm.valued else ""}\n')
    if args.cycles:
        print(fragment_report(asm))


if __name__ == '__main__':
    main()
