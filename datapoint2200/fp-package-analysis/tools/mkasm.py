#!/usr/bin/env python3
"""mkasm.py IMAGE MAP OUTDIR: generate the annotated listing (Datapoint 2200 assembler, fp-package.asm) and
the Intel 8008 port (asm8008 syntax, fp-package-8008.asm) from the BASCAL load image.

The image (16 KiB, BASCAL's load image from DDHF cassette 0000435 side A) is reference material and is not part
of this directory; the generated sources reassemble to its bytes (tests/test_roundtrip.py).
"""
import sys, os, math, re
from fractions import Fraction
sys.path.insert(0, os.path.dirname(__file__))
from annotations import ROUTINES, SYMBOLS, CONSTS, EXTRA_ENTRIES, PATCHED_CALLS, APP_HOLE, PARITY_SITES, BLOCKS

REG = 'ABCDEHLM'; ALU = ['AD', 'AC', 'SU', 'SB', 'ND', 'XR', 'OR', 'CP']; FF = 'CZSP'

def decode(op):
    hi, mid, lo = op >> 6, (op >> 3) & 7, op & 7
    if op in (0, 1, 0o377): return ('HALT', 1, 'halt')
    if hi == 0:
        if lo == 6 and mid != 7: return ('L' + REG[mid], 2, 'imm')
        if lo == 4: return (ALU[mid], 2, 'imm')
        if op == 7: return ('RETURN', 1, 'ret')
        if lo == 3: return (('RT' if mid & 4 else 'RF') + FF[mid & 3], 1, 'rcc')
        if op == 0o002: return ('SLC', 1, 'seq')
        if op == 0o012: return ('SRC', 1, 'seq')
        return (None, 1, 'undef')
    if hi == 1:
        if op == 0o104: return ('JMP', 3, 'jmp')
        if op == 0o106: return ('CALL', 3, 'call')
        if lo == 0: return (('JT' if mid & 4 else 'JF') + FF[mid & 3], 3, 'jcc')
        if lo == 2: return (('CT' if mid & 4 else 'CF') + FF[mid & 3], 3, 'ccall')
        return (None, 1, 'undef')
    if hi == 2: return (ALU[mid] + REG[lo], 1, 'seq')
    if op == 0o300: return ('NOP', 1, 'seq')
    return ('L' + REG[mid] + REG[lo], 1, 'seq')

# 2200 mnemonic -> 8008 (MCS-8) mnemonic
def m8008(m):
    if m in ('L' + r for r in REG[:7]): return m + 'I'
    if m in ALU: return m + 'I'
    return {'SLC': 'RLC', 'SRC': 'RRC', 'RETURN': 'RET', 'CALL': 'CAL', 'NOP': 'LAA', 'HALT': 'HLT'}.get(m, m)

def o2200(v): return '0' if v == 0 else '0%o' % v
def o8008(v): return '%oB' % v

def fp5(b):
    e = b[0] - 256 if b[0] & 0x80 else b[0]
    m = int.from_bytes(b[1:5], 'big')
    if m & (1 << 31): m -= 1 << 32
    return Fraction(m, 1 << 31) * Fraction(2) ** e, e, m

def exact_dec(fr, digits=12):
    if fr == 0: return '0'
    x = float(fr)
    return f'{x:.{digits}g}'

KNOWN = {'1': 1.0, '2': 2.0, 'log2(e)': 1 / math.log(2), 'ln 2': math.log(2), '2/ln 2': 2 / math.log(2), '2/pi': 2 / math.pi,
         'pi/2': math.pi / 2, 'pi': math.pi, 'pi/4': math.pi / 4, 'tan(pi/8)': math.sqrt(2) - 1, '-1/3': -1 / 3}

def main():
    img, mapf, outdir = sys.argv[1:4]
    mem = open(img, 'rb').read()
    loaded = set()
    for r in open(mapf).read().split():
        lo, hi = (int(x, 16) for x in r.split('-'))
        loaded.update(range(lo, hi + 1))
    LO, HI = 0x0200, 0x17dd
    pkg = sorted(a for a in loaded if LO <= a <= HI and not (APP_HOLE[0] <= a <= APP_HOLE[1]))
    pkgset = set(pkg)
    # code: recursive descent from the annotated entries
    code, targets = {}, {}
    work = [a for a in ROUTINES if a != 0x0912] + EXTRA_ENTRIES
    while work:
        a = work.pop()
        while a in pkgset and a not in code and a not in PATCHED_CALLS:
            m, n, k = decode(mem[a])
            if k == 'undef' or any((a + i) not in pkgset for i in range(n)): break
            code[a] = (m, n, k)
            if n == 3:
                t = (mem[a + 1] | mem[a + 2] << 8) & 0x3fff
                targets.setdefault(t, set()).add(a)
                if not (APP_HOLE[0] <= t <= APP_HOLE[1]): work.append(t)
            if k in ('jmp', 'ret', 'halt'): break
            a += n
    covered = set()
    for a, (m, n, k) in code.items(): covered.update(range(a, a + n))
    # names
    names = {a: r[0] for a, r in ROUTINES.items()}
    for a, (nm, _) in SYMBOLS.items(): names.setdefault(a, nm)
    for a, (nm, _) in CONSTS.items(): names.setdefault(a, nm)
    for a in PATCHED_CALLS: names[a] = PATCHED_CALLS[a]
    for t in list(targets) + EXTRA_ENTRIES:
        if t not in names: names[t] = 'L%04X' % t
    assert len(set(names.values())) == len(names), 'duplicate label'
    for nm in names.values(): assert re.match(r'^[A-Z][A-Z0-9]{0,5}$', nm), nm
    emitted_labels = {a for a in names if a in pkgset}
    # routine spans and static call depth
    starts = sorted(a for a in ROUTINES if a in pkgset)
    def span(a):
        nxt = [s for s in starts if s > a]
        return range(a, nxt[0] if nxt else HI + 1)
    callees = {}
    for a in starts:
        cs = set()
        for b in span(a):
            if b in code:
                m, n, k = code[b]
                if k in ('call', 'ccall', 'jmp', 'jcc'):
                    t = (mem[b + 1] | mem[b + 2] << 8) & 0x3fff
                    owner = max([s for s in starts if s <= t], default=None)
                    if owner is not None and owner != a and t in ROUTINES or (owner is not None and owner != a):
                        cs.add((owner, k in ('call', 'ccall')))
        if a in (0x0db2, 0x0dcb, 0x0de1):          # the RAM CALLs: byte and bit workers
            cs |= {(0x0e16, True), (0x0e65, True), (0x0e8d, True)}
        callees[a] = cs
    memo = {}
    def depth(a, stack=()):
        if a in memo: return memo[a]
        if a in stack: return 0
        d = 0
        for (c, is_call) in callees.get(a, ()):
            d = max(d, depth(c, stack + (a,)) + (1 if is_call else 0))
        memo[a] = d
        return d
    callers = {}
    for a in starts:
        for (c, is_call) in callees[a]:
            callers.setdefault(c, set()).add(a)

    # workspace cells referenced (LL/LH pairs and lone LL with H known = 027 octal page)
    def hl_ref(a):
        """value loaded by LL at a followed by LH at a+2 (the HL compound), else None"""
        if mem[a] == 0o066 and mem[a + 2] == 0o056 and (a + 2) in code and (a + 2) not in names:
            return mem[a + 1] | mem[a + 3] << 8
        return None
    def de_ref(a):
        if mem[a] == 0o046 and mem[a + 2] == 0o036 and (a + 2) in code and (a + 2) not in names:
            return mem[a + 1] | mem[a + 3] << 8
        return None
    sym_at = {a: nm for a, (nm, _) in SYMBOLS.items()}
    sym_at.update({a: r[0] for a, r in ROUTINES.items()})
    sym_at.update({a: c[0] for a, c in CONSTS.items()})
    def symname(v):
        if v in names: return names[v]
        if v in sym_at: return sym_at[v]
        for k in range(1, 5):
            if (v - k) in names and ((v - k) in SYMBOLS or (v - k) in CONSTS or (v - k) in PATCHED_CALLS or (v - k) in (0x0245, 0x0248, 0x024b, 0x024e, 0x0251, 0x1737, 0x173a, 0x173d, 0x162e, 0x14b1)):
                return f'{names[v - k]}+{k}'
        if 0x0224 <= v <= 0x0244: return 'T%04X' % v
        if 0x1700 <= v <= 0x17ff: return 'W%04X' % v
        return None
    equs = {}
    def need_equ(v):
        nm = symname(v)
        if nm and '+' not in nm and v not in emitted_labels: equs[v] = nm
        return nm

    out22, out80 = [], []
    def both(s22, s80=None):
        out22.append(s22); out80.append(s80 if s80 is not None else s22)
    def comment(text):
        for line in text.split('\n'):
            out22.append(('. ' + line).rstrip()); out80.append(('* ' + line).rstrip())
    def wrap(text, width=100):
        words, lines, cur = text.split(), [], ''
        for w in words:
            if len(cur) + len(w) + 1 > width: lines.append(cur); cur = w
            else: cur = (cur + ' ' + w).strip()
        if cur: lines.append(cur)
        return '\n'.join(lines)
    def field(label, instr, operand, cmt):
        s = f'{label:<7s}{instr:<7s}{operand:<10s}'
        return (s + (' ' + cmt if cmt else '')).rstrip()

    # body
    body22, body80 = [], []
    out22_hdr, out80_hdr = out22, out80
    out22, out80 = body22, body80
    a = pkg[0]; prev = None
    hreg = [None]
    pkg_iter = 0
    while a <= HI:
        if a not in pkgset:
            a += 1; continue
        if prev is None or a != prev:
            both(field('', 'SET', o2200(a), f'{a:04X} hex'), field('', 'ORG', o8008(a), f'{a:04X} hex'))
        lab = names.get(a, '') if a in emitted_labels else ''
        if lab: hreg[0] = None
        if a in ROUTINES and a in pkgset:
            nm, long, purpose = ROUTINES[a]
            sp = span(a)
            cells = sorted({v for b in sp if b in code for v in [hl_ref(b), de_ref(b)] if v is not None and symname(v) and v >= 0x0200 and not (v in ROUTINES)})
            cl = sorted(names[c] for c in callers.get(a, ()) if c in names)
            ce = sorted({names[c] for (c, _) in callees.get(a, ()) if c in names})
            comment('-' * 96)
            comment(f'{nm}: {long}')
            if purpose: comment(wrap(purpose))
            else: comment('Purpose: not yet annotated.')
            if cl: comment(wrap('Reached from: ' + ', '.join(cl)))
            if ce: comment(wrap('Goes to: ' + ', '.join(ce)))
            if cells: comment(wrap('Workspace: ' + ', '.join(symname(v) for v in cells)))
            comment(f'Call depth below this entry (static): {depth(a)}')
            comment('-' * 96)
        if a in BLOCKS:
            for line in BLOCKS[a]: comment(line)
        if a in PARITY_SITES:
            for line in wrap(PARITY_SITES[a][2], 96).split('\n'): comment(line)
        if a in PATCHED_CALLS:
            both(field(lab, 'DC', o2200(mem[a]), 'CALL; its address field is written at run time'),
                 field(lab, 'DEF', o8008(mem[a]), 'CAL; its address field is written at run time'))
            both(field('', 'SK', '2', ''), field('', 'ORG', '*+2', ''))
            prev = a + 3; a += 3; continue
        if a in code:
            m, n, k = code[a]
            if a in PARITY_SITES:
                m22, m80, _ = PARITY_SITES[a]
                t = (mem[a + 1] | mem[a + 2] << 8) & 0x3fff if n == 3 else None
                op = names.get(t, '') if t is not None else ''
                both(field(lab, m22, op, '2200: parity odd = normalised'), field(lab, m80, op, '8008: parity even = NOT normalised (changed from the 2200 code)'))
                prev = a + n; a += n; continue
            hv = hl_ref(a); dv = de_ref(a)
            if hv is not None or dv is not None:
                v = hv if hv is not None else dv
                nm = need_equ(v)
                c = names.get(v) or sym_at.get(v)
                long = ''
                if v in SYMBOLS: long = SYMBOLS[v][1]
                elif v in CONSTS: long = CONSTS[v][1]
                elif v in ROUTINES: long = ROUTINES[v][1]
                comp = 'HL' if hv is not None else 'DE'
                if nm:
                    s22 = field(lab, comp, nm, long)
                else:
                    s22 = field(lab, comp, o2200(v), '')
                r1, r2 = ('L', 'H') if comp == 'HL' else ('E', 'D')
                s80a = field(lab, f'L{r1}I', o8008(v & 0xff), f'{comp} {nm or o8008(v)}' + (f': {long}' if long else ''))
                s80b = field('', f'L{r2}I', o8008(v >> 8), '')
                out22.append(s22); out80.append(s80a); out80.append(s80b)
                if comp == 'HL': hreg[0] = v >> 8
                prev = a + 4; a += 4; continue
            cmt = ''
            if n == 1:
                s22 = field(lab, m, '', ''); s80 = field(lab, m8008(m), '', '')
            elif n == 2:
                v = mem[a + 1]
                cm2 = ''
                if m == 'LH': hreg[0] = v
                if m == 'LL' and hreg[0] is not None:
                    cell = hreg[0] << 8 | v
                    if symname(cell): cm2 = '-> ' + symname(cell)
                s22 = field(lab, m, o2200(v), cm2); s80 = field(lab, m8008(m), o8008(v), cm2)
            else:
                t = (mem[a + 1] | mem[a + 2] << 8) & 0x3fff
                if APP_HOLE[0] <= t <= APP_HOLE[1]:
                    s22 = field(lab, m, o2200(t), 'into BASCAL application code (not part of the package)')
                    s80 = field(lab, m8008(m), o8008(t), 'BASCAL application code in the original: do not call')
                else:
                    tn = names[t]
                    cmt = ROUTINES[t][1] if t in ROUTINES and t != a else ''
                    s22 = field(lab, m, tn, cmt); s80 = field(lab, m8008(m), tn, cmt)
            out22.append(s22); out80.append(s80)
            if k in ('call', 'ccall') or m in ('LHA','LHB','LHC','LHD','LHE','LHL','LHM'): hreg[0] = None
            prev = a + n; a += n; continue
        # data
        if 0x0255 <= a <= 0x0317 and (a - 0x0255) % 5 == 0:
            b = mem[a:a + 5]; fr, e, mm = fp5(b)
            name = ''
            for k2, x in KNOWN.items():
                if abs(float(fr) - x) <= abs(x) * 2e-9: name = k2
            cm = f'= {exact_dec(fr)}' + (f'  ({CONSTS[a][1]})' if a in CONSTS else '') + f'  [m/2^31 * 2^{e}, m = {mm}]'
            both(field(lab, 'DC', ','.join(o2200(x) for x in b), cm), field(lab, 'DEF', ','.join(o8008(x) for x in b), cm))
            prev = a + 5; a += 5; continue
        if 0x0938 <= a <= 0x09a0 and (a - 0x0938) % 5 == 0:
            lo_, hi_, al, ah, nx = mem[a:a + 5]
            act = al | ah << 8
            ch = lambda c: f"'{chr(c)}'" if 32 < c < 127 and chr(c) not in "'#" else o2200(c)
            ch8 = lambda c: f"'{chr(c)}'" if 32 < c < 127 and chr(c) not in "'" else o8008(c)
            nst = 0x0900 + nx
            dc = lambda c: 'space' if c == 32 else (chr(c) if 32 < c < 127 else ('any' if c in (0, 0o177) else str(c)))
            rng_ = 'any other character' if (lo_, hi_) == (0, 0o177) else (dc(lo_) if lo_ == hi_ else f'{dc(lo_)}..{dc(hi_)}')
            cm = f'{rng_} -> {names.get(act, hex(act))}' + (f', then state {names.get(nst)}' if nx else ' (the number ends here)')
            both(field(lab, 'DC', f'{ch(lo_)},{ch(hi_)}', ''), field(lab, 'DEF', f'{ch8(lo_)},{ch8(hi_)}', ''))
            both(field('', 'DA', names.get(act, o2200(act)), cm), field('', 'DAD', names.get(act, o8008(act)), cm))
            nsym = names.get(nst)
            if nx == 0: both(field('', 'DC', '0', 'no next state'), field('', 'DEF', '0', 'no next state'))
            else: both(field('', 'DC', f'{nsym}-04400', 'next state'), field('', 'DEF', f'{nsym}-4400B', 'next state'))
            prev = a + 5; a += 5; continue
        # other data: runs of bytes up to the next label/code/known boundary, 8 per line
        b0 = a; run = []
        while a <= HI and a in pkgset and a not in code and a not in PATCHED_CALLS and (a == b0 or a not in emitted_labels) and len(run) < 8 and not (a != b0 and (a in BLOCKS)):
            run.append(mem[a]); a += 1
        cm = ''
        if 0x175d <= b0 <= 0x1798:
            cm = 'signed: ' + ' '.join(str(x - 256 if x > 127 else x) for x in run)
        elif 0x1799 <= b0 <= 0x17dd:
            cm = 'see the power-of-ten notes in the README'
        elif b0 >= 0x1741 and b0 <= 0x174d:
            cm = {0x1741: 'KONEL: 00 | 00 00 00 01', 0x1746: 'KRUP: 00 | 00 00 01, 5th byte shared with KRDN', 0x174a: 'KRDN: 00 | FF FF FF (and 00 from the next byte)'}.get(b0, '')
        if b0 in (0x171f,): cm = 'TOL = 2'
        both(field(lab, 'DC', ','.join(o2200(x) for x in run), cm), field(lab, 'DEF', ','.join(o8008(x) for x in run), cm))
        prev = a
    both(field('', 'END', '', ''))

    # header
    out22, out80 = out22_hdr, out80_hdr
    HDR = open(os.path.join(os.path.dirname(__file__), 'header.txt')).read().rstrip('\n')
    HDR8 = open(os.path.join(os.path.dirname(__file__), 'header-8008.txt')).read().rstrip('\n')
    for line in HDR.split('\n'): out22.append(('. ' + line).rstrip())
    for line in HDR8.split('\n'): out80.append(('* ' + line).rstrip())
    comment('')
    comment('Workspace and other symbols outside the assembled ranges')
    for v in sorted(equs):
        long = SYMBOLS.get(v, ('', ''))[1] or (ROUTINES[v][1] if v in ROUTINES else '')
        out22.append(field(equs[v], 'EQU', o2200(v), long)); out80.append(field(equs[v], 'EQU', o8008(v), long))
    final22 = out22 + body22; final80 = out80 + body80
    # the 8008 port: a note line at the top
    open(os.path.join(outdir, 'fp-package.asm'), 'w', encoding='ascii').write('\n'.join(final22) + '\n')
    open(os.path.join(outdir, 'fp-package-8008.asm'), 'w', encoding='ascii').write('\n'.join(final80) + '\n')
    # cross-reference
    with open(os.path.join(outdir, 'xref.txt'), 'w') as f:
        f.write('Cross-reference: label, address (octal and hex), referenced from (hex)\n\n')
        for v in sorted(names):
            refs = sorted(targets.get(v, ()))
            f.write(f'{names[v]:<7s} {v:06o} {v:04X}  ' + ' '.join(f'{r:04X}' for r in refs) + '\n')
    unc = [x for x in pkg if x not in covered]
    print(f'package bytes {len(pkg)}, code bytes {len(covered)}, instructions {len(code)}, labels {len(names)}, equ {len(equs)}')
    for a in BLOCKS:
        if a not in code and a not in pkgset: print('warning: block comment at %04X not at an assembled address' % a)
        elif a in pkgset and a not in code and not (0x0255 <= a <= 0x0317 or 0x0938 <= a <= 0x09a0 or a >= 0x171d):
            print('warning: block comment at %04X inside data' % a)
        elif a in code: pass
    bad = [a for a in BLOCKS if a in pkgset and a not in code and a not in emitted_labels and not (0x0255 <= a <= 0x0317 or 0x0938 <= a <= 0x09a0 or a >= 0x171d)]
    nonstart = [a for a in BLOCKS if a in pkgset and a in covered and a not in code]
    if nonstart: print('warning: block comment inside an instruction:', ' '.join('%04X' % a for a in nonstart))

if __name__ == '__main__':
    main()
