#!/usr/bin/env python3
"""A host interpreter for the subset of IBM 5100 BASIC (SA21-9217-3) that the 5100 chess programs use.

Purpose: fast logic tests (perft, positions) of the exact program text that is typed into the emulated 5100. It is
not a 5100 BASIC: it accepts only the statements the chess programs use, numbers are Python floats (integers in the
programs stay exact), and it counts executed statements so a rough cost can be compared with the emulator's clock.
The emulator run is the authority; this tool only shortens the edit-test loop.

Usage: bas5100.py PROGRAM.BAS [--input FILE] [--max-statements N]
"""
import math, re, sys

class Halt(Exception):
    pass

TOK = re.compile(r"\s*(?:(\d+\.\d*|\.\d+|\d+)|('(?:[^']|'')*')|(INT|ABS|RND|STR|SGN|SQR|[A-Z@#$][0-9]?\$?)|(<>|<=|>=|\*\*|[-+*/()=<>,;&|]))")

def tokenize(s):
    out, i = [], 0
    while i < len(s):
        if s[i] == ' ':
            i += 1
            continue
        m = TOK.match(s, i)
        if not m:
            raise SyntaxError(f"bad token at {s[i:]!r}")
        num, string, name, op = m.groups()
        if num is not None:
            out.append(('num', float(num)))
        elif string is not None:
            out.append(('str', string[1:-1].replace("''", "'")))
        elif name is not None:
            out.append(('name', name))
        else:
            out.append(('op', op))
        i = m.end()
    return out

FUNCS = {'INT', 'ABS', 'RND', 'STR', 'SGN', 'SQR'}

class Expr:
    """Recursive-descent compiler of an expression token list into a Python lambda source."""
    def __init__(self, toks):
        self.t, self.i = toks, 0
    def peek(self):
        return self.t[self.i] if self.i < len(self.t) else (None, None)
    def take(self):
        tok = self.peek()
        self.i += 1
        return tok
    def expect(self, v):
        k, x = self.take()
        if x != v:
            raise SyntaxError(f"expected {v}, got {x}")
    def expr(self):
        s = self.term()
        while self.peek() in (('op', '+'), ('op', '-')):
            o = self.take()[1]
            s = f"({s}{o}{self.term()})"
        return s
    def term(self):
        s = self.unary()
        while self.peek() in (('op', '*'), ('op', '/')):
            o = self.take()[1]
            s = f"({s}{o}{self.unary()})"
        return s
    def unary(self):
        if self.peek() in (('op', '-'), ('op', '+')):
            o = self.take()[1]
            return f"({o}{self.unary()})"
        return self.power()
    def power(self):
        s = self.atom()
        if self.peek() == ('op', '**'):
            self.take()
            s = f"({s}**{self.unary()})"
        return s
    def args(self):
        self.expect('(')
        a = [self.expr()]
        while self.peek() == ('op', ','):
            self.take()
            a.append(self.expr())
        self.expect(')')
        return a
    def atom(self):
        k, x = self.take()
        if k == 'num':
            return repr(x)
        if k == 'str':
            return repr(x)
        if k == 'op' and x == '(':
            s = self.expr()
            self.expect(')')
            return s
        if k == 'name':
            if x in ('INT', 'ABS', 'SGN', 'SQR') and self.peek() == ('op', '('):
                a = self.args()
                return {'INT': f"math.floor({a[0]})", 'ABS': f"abs({a[0]})", 'SGN': f"sgn({a[0]})", 'SQR': f"math.sqrt({a[0]})"}[x]
            if x == 'RND':
                if self.peek() == ('op', '('):
                    self.args()
                return "rnd()"
            if x == 'STR' and self.peek() == ('op', '('):
                a = self.args()
                return f"substr({a[0]},{a[1]},{a[2]})"
            if self.peek() == ('op', '('):
                a = self.args()
                return f"ref({x!r},{','.join(a)})"
            return f"V[{x!r}]"
        raise SyntaxError(f"bad atom {x}")

def compile_expr(toks):
    e = Expr(toks)
    s = e.expr()
    if e.i != len(toks):
        raise SyntaxError(f"trailing tokens {toks[e.i:]}")
    return s

def split_top(toks, sep):
    """Split a token list at top-level separators (not inside parentheses)."""
    parts, cur, depth = [], [], 0
    for t in toks:
        if t == ('op', '('):
            depth += 1
        elif t == ('op', ')'):
            depth -= 1
        if depth == 0 and t[0] == 'op' and t[1] in sep:
            parts.append((cur, t[1]))
            cur = []
        else:
            cur.append(t)
    parts.append((cur, None))
    return parts

class Program:
    def __init__(self, text, inputs=()):
        self.lines = {}
        for raw in text.splitlines():
            raw = raw.rstrip()
            if not raw.strip():
                continue
            m = re.match(r"\s*(\d+)\s?(.*)$", raw)
            self.lines[int(m.group(1))] = m.group(2)
        self.order = sorted(self.lines)
        self.pos = {n: i for i, n in enumerate(self.order)}
        self.code = [self.compile(n, self.lines[n]) for n in self.order]
        self.data = []
        for n in self.order:
            s = self.lines[n]
            if s.startswith('DATA'):
                for part, _ in split_top(tokenize(s[4:]), ','):
                    if part[0][0] == 'op':
                        self.data.append(-part[1][1])
                    else:
                        self.data.append(part[0][1])
        self.inputs = list(inputs)
        self.out = []
        self.count = 0
        self.seed = 0.5
        self.prof = {}

    def target(self, toks):
        """An assignment target: scalar, array element, or STR(X$,a,b)."""
        if toks[0] == ('name', 'STR') and len(toks) > 1 and toks[1] == ('op', '('):
            e = Expr(toks[1:])
            a = e.args()
            return ('str', a)
        name = toks[0][1]
        if len(toks) == 1:
            return ('scalar', name)
        e = Expr(toks[1:])
        a = e.args()
        return ('elem', name, a)

    def compile(self, n, s):
        for k in ('REM', 'DATA', 'DIM', 'FOR', 'NEXT', 'GOSUB', 'GOTO', 'RETURN', 'IF', 'PRINT', 'INPUT', 'READ',
                  'MAT READ', 'STOP', 'END', 'LET', 'RESTORE'):
            if s.startswith(k):
                return (k, self.compile_kw(k, s[len(k):], n))
        return ('LET', self.compile_kw('LET', s, n))

    def compile_kw(self, k, rest, n):
        if k in ('REM', 'DATA', 'STOP', 'END', 'RETURN', 'RESTORE'):
            return None
        toks = tokenize(rest)
        if k == 'DIM':
            out = []
            for part, _ in split_top(toks, ','):
                name = part[0][1]
                dims = [int(t[1]) for t in part if t[0] == 'num']
                out.append((name, dims))
            return out
        if k == 'FOR':
            # FOR V=a TO b [STEP c]
            return None
        if k == 'LET':
            parts = split_top(toks, '=')
            # the last part is the expression; earlier parts are targets separated by commas
            expr = compile_expr(parts[-1][0])
            targets = []
            for p, _ in parts[:-1]:
                for q, _ in split_top(p, ','):
                    targets.append(self.target(q))
            return (targets, expr)
        return rest

    # The keyword-level parse is done at run time for the remaining statements (simple, the programs are small).

    def run(self, max_statements=10**9, trace=False):
        V = {}
        arrays = {}
        def ref(name, *ix):
            a = arrays.get(name)
            if a is None:
                raise RuntimeError(f"array {name} not dimensioned")
            idx = [int(math.floor(x)) for x in ix]
            dims = a[0]
            for d, x in zip(dims, idx):
                if not 1 <= x <= d:
                    raise IndexError(f"{name}{tuple(idx)} outside {dims}")
            flat = idx[0] - 1 if len(idx) == 1 else (idx[0] - 1) * dims[1] + idx[1] - 1
            return a[1][flat]
        def setref(name, ix, val):
            a = arrays[name]
            idx = [int(math.floor(x)) for x in ix]
            dims = a[0]
            for d, x in zip(dims, idx):
                if not 1 <= x <= d:
                    raise IndexError(f"{name}{tuple(idx)} outside {dims}")
            flat = idx[0] - 1 if len(idx) == 1 else (idx[0] - 1) * dims[1] + idx[1] - 1
            a[1][flat] = val
        def substr(s, a, b):
            a, b = int(a), int(b)
            return s[a - 1:a - 1 + b]
        def rnd():
            self.seed = (self.seed * 9821 + 0.211327) % 1
            return self.seed
        def sgn(x):
            return (x > 0) - (x < 0)
        env = {'V': V, 'ref': ref, 'substr': substr, 'rnd': rnd, 'sgn': sgn, 'math': math}
        cache = {}
        def ev(src):
            c = cache.get(src)
            if c is None:
                c = cache[src] = compile(src, '<bas>', 'eval')
            return eval(c, env)
        def pad(s):
            return (s + ' ' * 18)[:18] if len(s) <= 18 else s[:18]
        def getv(name):
            if name not in V:
                V[name] = ' ' * 18 if name.endswith('$') else 0.0
            return V[name]
        datap = 0
        stack = []   # GOSUB return positions
        fors = {}    # var -> (limit, step, body_pos)
        pc = 0
        line_out = ''
        n_lines = len(self.order)
        while pc < n_lines:
            self.count += 1
            if self.count > max_statements:
                raise Halt(f"statement budget reached at line {self.order[pc]}")
            ln = self.order[pc]
            self.prof[ln] = self.prof.get(ln, 0) + 1
            kind, comp = self.code[pc]
            s = self.lines[ln]
            if trace:
                print(f"{ln} {s}", file=sys.stderr)
            nxt = pc + 1
            if kind in ('REM', 'DATA'):
                pass
            elif kind == 'LET':
                targets, expr = comp
                for name in re.findall(r"V\['([^']+)'\]", expr):
                    getv(name)
                val = ev(expr)
                for t in targets:
                    if t[0] == 'scalar':
                        V[t[1]] = pad(val) if t[1].endswith('$') else val
                    elif t[0] == 'elem':
                        ix = [ev(a) for a in t[2]]
                        setref(t[1], ix, pad(val) if t[1].endswith('$') else val)
                    else:
                        varsrc, a, b = t[1]
                        name = re.match(r"V\['([^']+)'\]", varsrc)
                        cur = getv(name.group(1)) if name else None
                        a, b = int(ev(a)), int(ev(b))
                        new = cur[:a - 1] + (val + ' ' * b)[:b] + cur[a - 1 + b:]
                        V[name.group(1)] = new[:max(18, len(cur))]
            elif kind == 'DIM':
                for name, dims in comp:
                    size = 1
                    for d in dims:
                        size *= d
                    arrays[name] = (dims, [' ' * 18 if name.endswith('$') else 0.0] * size)
            elif kind == 'FOR':
                m = re.match(r"FOR\s*([A-Z][0-9]?)\s*=(.*?)\bTO\b(.*?)(?:\bSTEP\b(.*))?$", s)
                var, a, b, c = m.groups()
                start = ev(compile_expr(tokenize(a)))
                limit = ev(compile_expr(tokenize(b)))
                step = ev(compile_expr(tokenize(c))) if c else 1.0
                V[var] = start
                if (step >= 0 and start > limit) or (step < 0 and start < limit):
                    # skip to the matching NEXT
                    depth, p = 0, pc + 1
                    while True:
                        t = self.lines[self.order[p]]
                        if t.startswith('FOR'):
                            depth += 1
                        elif t.startswith('NEXT'):
                            if depth == 0 and t[4:].strip() == var:
                                break
                            if t[4:].strip() != var:
                                depth -= 1 if depth else 0
                        p += 1
                    nxt = p + 1
                else:
                    fors[var] = (limit, step, pc + 1)
            elif kind == 'NEXT':
                var = s[4:].strip()
                limit, step, body = fors[var]
                V[var] += step
                if (step >= 0 and V[var] <= limit) or (step < 0 and V[var] >= limit):
                    nxt = body
            elif kind in ('GOTO', 'GOSUB'):
                rest = s[len(kind):]
                if ' ON ' in rest or rest.strip().find('ON') > 0:
                    targets, e = rest.split('ON', 1)
                    k = int(math.floor(ev(compile_expr(tokenize(e)))))
                    tl = [int(x) for x in targets.split(',')]
                    if 1 <= k <= len(tl):
                        if kind == 'GOSUB':
                            stack.append(pc + 1)
                        nxt = self.pos[tl[k - 1]]
                else:
                    if kind == 'GOSUB':
                        stack.append(pc + 1)
                        if len(stack) > 24:
                            raise RuntimeError(f"GOSUB nesting {len(stack)} at {ln}")
                    nxt = self.pos[int(rest)]
            elif kind == 'RETURN':
                nxt = stack.pop()
            elif kind == 'IF':
                m = re.match(r"IF(.*)\b(?:THEN|GOTO)\s*(\d+)\s*$", s)
                cond, target = m.groups()
                if self.cond(cond, ev, getv):
                    nxt = self.pos[int(target)]
            elif kind == 'PRINT':
                line_out = self.do_print(s[5:], ev, getv, line_out)
            elif kind == 'INPUT':
                if not self.inputs:
                    if line_out:
                        self.out.append(line_out)
                    raise Halt("input exhausted")
                vals = self.inputs.pop(0)
                self.out.append(line_out + '?' + vals)
                line_out = ''
                names = [p.strip() for p in s[5:].split(',')]
                items = [v.strip() for v in vals.split(',')]
                for name, item in zip(names, items):
                    V[name] = pad(item.strip("'")) if name.endswith('$') else float(item)
            elif kind == 'READ':
                for p, _ in split_top(tokenize(s[4:]), ','):
                    t = self.target(p)
                    val = self.data[datap]
                    datap += 1
                    if t[0] == 'scalar':
                        V[t[1]] = pad(val) if t[1].endswith('$') else val
                    else:
                        setref(t[1], [ev(a) for a in t[2]], pad(val) if t[1].endswith('$') else val)
            elif kind == 'MAT READ':
                for name in [x.strip() for x in s[8:].split(',')]:
                    dims, vals = arrays[name]
                    for i in range(len(vals)):
                        vals[i] = self.data[datap]
                        datap += 1
            elif kind in ('STOP', 'END'):
                break
            else:
                raise RuntimeError(f"unsupported statement {s}")
            pc = nxt
        if line_out:
            self.out.append(line_out)

    def cond(self, c, ev, getv):
        toks = tokenize(c)
        parts = split_top(toks, '&|')
        res, op = None, None
        for p, sep in parts:
            rel = next(i for i, t in enumerate(p) if t[0] == 'op' and t[1] in ('=', '<>', '<', '>', '<=', '>='))
            a = compile_expr(p[:rel])
            b = compile_expr(p[rel + 1:])
            for name in re.findall(r"V\['([^']+)'\]", a + b):
                getv(name)
            x, y = ev(a), ev(b)
            if isinstance(x, str):
                n = max(len(x), len(y), 18)
                x, y = x.ljust(n), y.ljust(n)
            o = p[rel][1]
            r = {'=': x == y, '<>': x != y, '<': x < y, '>': x > y, '<=': x <= y, '>=': x >= y}[o]
            res = r if res is None else (res and r if op == '&' else res or r)
            op = sep
        return res

    def do_print(self, rest, ev, getv, line_out):
        toks = tokenize(rest)
        if not toks:
            self.out.append(line_out)
            return ''
        parts = split_top(toks, ',;')
        for p, sep in parts:
            if p:
                src = compile_expr(p)
                for name in re.findall(r"V\['([^']+)'\]", src):
                    getv(name)
                v = ev(src)
                if isinstance(v, str):
                    text = v if p[0][0] == 'str' else v.rstrip()
                else:
                    iv = int(v) if v == int(v) else v
                    s = (' ' if v >= 0 else '') + str(abs(iv) if iv >= 0 else iv).lstrip()
                    s = s if v >= 0 else '-' + str(abs(iv))
                    n = len(s)
                    width = 6 if n <= 4 else 9 if n <= 7 else 12 if n <= 10 else 15
                    text = s.ljust(width) if sep in (';', None) else s.ljust(18)
                line_out += text
            if sep == ',':
                line_out = line_out.ljust((len(line_out) + 17) // 18 * 18)
        if len(parts) > 1 and not parts[-1][0]:
            return line_out
        self.out.append(line_out)
        return ''

def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('program')
    ap.add_argument('--input', help='a file of input lines (one per INPUT)')
    ap.add_argument('--max-statements', type=int, default=10**9)
    ap.add_argument('--trace', action='store_true')
    a = ap.parse_args()
    inputs = open(a.input).read().splitlines() if a.input else []
    p = Program(open(a.program).read(), inputs)
    try:
        p.run(a.max_statements, a.trace)
    except Halt as h:
        p.out.append(f"[halt: {h}]")
    print("\n".join(p.out))
    print(f"[{p.count} statements]", file=sys.stderr)

if __name__ == '__main__':
    main()
