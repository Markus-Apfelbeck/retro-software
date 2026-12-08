"""Write asm8008 source from the transcription (one row per printed instruction or data byte).

usage: gen_asm.py TRANSCRIPTION.tsv PAGEMAP.tsv PREFIX OUT.asm [options]
  PREFIX            citation prefix for the page lines ('S' gives '* S 12-28')
  --users A=NAME,.. user-supplied addresses (printed ttt) at address A get the symbol NAME (03213=USROUT)
  --ext CORE.tsv    an EQU header for the main program's labels the source uses (with TRANSCRIPTION.tsv.ext,
                    names the supplement gives to unlabelled addresses of the main program)
  --org LO-HI:SYM   pages LO-HI (octal) are written as ORG SYM+offset, so the part can be moved
  --patches OUT2    with --org: the rows outside LO-HI (the patches to the main program) go to OUT2
  --imm V=EXPR,..   LHI, LDI and CPI immediates of value V (octal) are written as EXPR (page bytes)
  --data PP AAA=EXPR a data byte written as EXPR
  --comments TSV    data comments read from the scan by eye (addr, comment)
The source carries the page lines and the printed comments only; markers (**, @@, tt, $$) stay as printed.
"""
import sys, csv, re
res, pmap, prefix, out = sys.argv[1:5]
users = {}
ext = None
orgrel = None
patches = None
immsub = {}
cmts = {}
datasub = {}
args = sys.argv[5:]
while args:
    if args[0] == '--users':
        for kv in args[1].split(','):
            k, v = kv.split('=')
            users[k] = v
        args = args[2:]
    elif args[0] == '--ext':
        ext = args[1]; args = args[2:]
    elif args[0] == '--org':      # PAGE:SYM  -> ORG SYM+offset for addresses on pages >= PAGE (octal)
        pg_, sym_ = args[1].split(':'); lo_, _, hi_ = pg_.partition('-')
        orgrel = (int(lo_, 8), sym_, int(hi_ or lo_, 8) if hi_ else 0o77); args = args[2:]
    elif args[0] == '--patches':  # with --org: the rows outside LO-HI are written to this file
        patches = args[1]; args = args[2:]
    elif args[0] == '--imm':      # VALUE=EXPR,... for L?I / CPI immediates (octal VALUE)
        for kv in args[1].split(','):
            k, v = kv.split('='); immsub[int(k, 8)] = v
        args = args[2:]
    elif args[0] == '--data':     # PP AAA=EXPR for single data bytes
        for kv in args[1].split(','):
            k, v = kv.split('='); datasub[k] = v
        args = args[2:]
    elif args[0] == '--comments':  # addr<TAB>comment, read by eye from the scan
        for ln_ in open(args[1]):
            k_, v_ = ln_.rstrip('\n').split('\t'); cmts[k_] = v_
        args = args[2:]
    else:
        sys.exit('bad args')
pm = {}
for ln in open(pmap):
    f = ln.rstrip('\n').split('\t')
    if f[0].isdigit():
        pm[int(f[0])] = f[1]
rows = list(csv.DictReader(open(res), delimiter='\t'))
def octal(v, w=3):
    return f'{v:0{w}o}B'
def addr(s):
    p, o = s.split(); return int(p, 8) * 256 + int(o, 8)
def write(rows, out):
    L = []
    loc = None
    page = None
    for r in rows:
        a = addr(r['addr'])
        data = r['bytes'].split()
        bp = pm.get(int(r['pdf_page']), '?')
        if r['mnemonic'] == 'DATA' and all(x == 'XXX' for x in data):
            continue  # printed XXX: not assigned, not assembled
        if bp != page:
            L.append(f'* {prefix} {bp}')
            page = bp
        if loc != a:
            if orgrel and orgrel[0] <= (a >> 8) <= orgrel[2]:
                L.append(f'         ORG {orgrel[1]}+{octal(a - orgrel[0] * 256, 4):<11} {a >> 8:02o} {a & 255:03o} as printed')
            else:
                L.append(f'         ORG {octal(a, 5):<16} {a >> 8:02o} {a & 255:03o}')
        labels = [x for x in r['label'].split(',') if x]
        for extra in labels[1:]:
            L.append(f'{extra:<8} EQU *')
        lab = labels[0] if labels else ''
        mk = ' '.join(dict.fromkeys(r['marker'].split()))
        if r['mnemonic'] == 'DATA':
            stmt = f'DEF {",".join(octal(int(x, 8)) for x in data)}'
            if r['addr'] in datasub:
                stmt = f'DEF {datasub[r["addr"]]}'
            cmt = r['printed_text'].strip()
            cmt = re.split(r'<br>|\s\d\d ?\d{3}\s|\s{2,}\d\d\d', cmt)[0]
            cmt = re.sub(r'^(?:[0-7]{3}\s*)+', '', cmt).replace('$$', '').replace('**', '').strip()
            if cmt == '(gap)' or not re.search(r'[A-Za-z/]', cmt):
                cmt = ''
            cmt = re.sub(r'^[lIJ!|f](?=[A-Z][A-Z0-9]{1,3}$)', '/', cmt)[:44]
            if r['addr'] in cmts:
                cmt = cmts[r['addr']]
            elif cmts and re.fullmatch(r'/[A-Z][A-Z0-9]{1,2}', cmt) is None and r['addr'][:2] in {k[:2] for k in cmts}:
                cmt = cmt if not re.search(r'^/?[A-Z]{1,2}[0-9O]?$', cmt) else ''
        else:
            mn, opd = r['mnemonic'], r['operand']
            if opd.startswith('@'):
                name = opd[1:]
                if name == 'USER':
                    name = users.get(r['addr'].replace(' ', ''), 'USER')
                opd = name
            elif mn[1:] in ('I',) or (len(mn) == 3 and mn[2] == 'I'):
                v_ = int(opd, 8)
                opd = immsub[v_] if v_ in immsub and mn in ('LHI', 'LDI', 'CPI') else octal(v_)
            elif mn in ('INP', 'OUT', 'RST'):
                opd = octal(int(opd, 8), 1)
            elif opd and opd[0].isdigit():
                p, o = opd.split(); opd = octal(int(p, 8) * 256 + int(o, 8), 5)
            stmt = f'{mn} {opd}'.rstrip()
            cmt = ''
        line = f'{lab:<8} {stmt}'
        if mk or cmt:
            line = f'{line:<26} ' + ' '.join(x for x in (mk, cmt) if x)
        L.append(line.rstrip())
        loc = a + len(data)
    if ext:
        defined = {x for r in rows for x in r['label'].split(',') if x}
        used = {r['operand'] for r in rows if r['mnemonic'] in ('JMP', 'CAL') or r['mnemonic'][:1] in 'JC' and len(r['operand']) > 0}
        core = {}
        for r in csv.DictReader(open(ext), delimiter='\t'):
            for x in r['label'].split(','):
                if x:
                    core[x] = addr(r['addr'])
        import os
        if os.path.exists(res + '.ext'):
            for ln in open(res + '.ext'):
                a_, n_ = ln.rstrip('\n').split('\t')
                core.setdefault(n_, addr(a_))
        hdr = [f'* labels of the SCELBAL main program (S ch. 12) used here']
        for n in sorted(used - defined):
            if n in core:
                hdr.append(f'{n:<8} EQU {octal(core[n], 5):<16} {core[n] >> 8:02o} {core[n] & 255:03o}')
        L[:0] = hdr
    L.append('         END')
    open(out, 'w').write('\n'.join(L) + '\n')
if patches:   # the rows outside the moved pages (the patches to the main program) go to their own file
    inside = [r for r in rows if orgrel[0] <= addr(r['addr']) >> 8 <= orgrel[2]]
    write([r for r in rows if r not in inside], patches)
    write(inside, out)
else:
    write(rows, out)
