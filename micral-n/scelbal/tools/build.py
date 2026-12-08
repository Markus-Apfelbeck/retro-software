#!/usr/bin/env python3
"""SCELBAL on the Micral N: check the sources against the transcription, assemble, lay the parts over each
other, write the image.

usage: python3 tools/build.py ASM8008 OUTDIR

1. Regenerates src/core.asm, src/math.asm and src/strings.asm from transcription/*.tsv (tools/gen_asm.py) and
   requires them to equal the files in src/: the sources are the transcription, nothing else.
2. Assembles each of them with src/layout-printed.asm (the pages as printed) and compares every byte printed in
   the book or the supplement with the assembled byte. None may differ.
3. Assembles the Micral N build: the glue (page 00), the core (pages 01-32, 55-56), the Math Supplement (pages
   60-64), the Strings Supplement (pages 65-77) with src/layout-micral-n.asm, then the corrections in src/fixes/
   in name order. Lays them over each other and writes OUTDIR/scelbal.bin (16 K from address 0000),
   OUTDIR/scelbal.lst (every part's listing) and OUTDIR/overlay.txt (every byte a later part changes); and
   OUTDIR/scelbal-as-printed.bin, the same without the corrections (the program as the book printed it).

Rules of the overlay: the glue and the core may not overlap; a supplement may change bytes of the core (its
published patches) but not of the glue or of the other supplement; a correction may change anything, and every
change is listed in overlay.txt.
"""
import csv, glob, os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASM, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
TMP = tempfile.mkdtemp()
T = lambda *p: os.path.join(HERE, *p)

GEN = {
    'core.asm': ['transcription/core.tsv', 'transcription/pagemap-book.tsv', 'S',
                 '--users', '03213=USROUT,03221=USRIN,07074=UDEFX'],
    'math.asm': ['transcription/math.tsv', 'transcription/pagemap-math.tsv', 'MS',
                 '--ext', 'transcription/core.tsv', '--org', '50-54:MSORG', '--patches', 'math-patches.asm', '--imm', '053=MSPAGE+3,054=MSPAGE+4',
                 '--comments', 'transcription/math-comments.tsv'],
    'strings.asm': ['transcription/strings.tsv', 'transcription/pagemap-strings.tsv', 'SS',
                    '--ext', 'transcription/core.tsv', '--org', '42-54:SSORG', '--patches', 'strings-patches.asm', '--imm', '045=SSPAGE+3,041=SSBUFL',
                    '--data', '45 260=SSPAGE'],
}
# each program: its transcription and its source files (a supplement: its patches to the main program, then its
# own pages, which move)
PROGRAMS = {'core': ('transcription/core.tsv', ['core.asm']),
            'math': ('transcription/math.tsv', ['math-patches.asm', 'math.asm']),
            'strings': ('transcription/strings.tsv', ['strings-patches.asm', 'strings.asm'])}


def fail(msg):
    sys.exit('build: ' + msg)


def read(p):
    with open(p) as f:
        return f.read()


def assemble(name, text):
    """Assemble text; returns (image bytes, listing, {symbol: value}, {address} written)."""
    src, binf, lst = (os.path.join(TMP, name + x) for x in ('.asm', '.bin', '.lst'))
    with open(src, 'w') as f:
        f.write(text)
    p = subprocess.run([ASM, src, '-o', binf, '-l', lst], capture_output=True, text=True)
    errs = [ln for ln in (p.stdout + p.stderr).splitlines() if 'ERROR' in ln]
    if p.returncode or not os.path.exists(binf):
        return None, errs, {}, set()
    img, listing = open(binf, 'rb').read(), read(lst)
    syms, wrote, in_syms = {}, set(), False
    for ln in listing.splitlines():
        if ln.strip().startswith('SYMBOL'):
            in_syms = True
            continue
        if in_syms:
            m = re.match(r'\s*\d+: (\S+)\s+([0-7]+)\s*$', ln)
            if m:
                syms[m.group(1)] = int(m.group(2), 8)
            continue
        m = re.match(r'([0-7]{5})  ([0-7]{3}(?: [0-7]{3})*)(?:\s|$)', ln)
        if m:
            a = int(m.group(1), 8)
            wrote.update(range(a, a + len(m.group(2).split())))
    return img, listing, syms, wrote


def assemble_with(name, text, *tables):
    """Assemble, supplying each undefined symbol from the tables (first match) as an EQU at the top."""
    hdr = {}
    for _ in range(50):
        h = ''.join(f'{k:<8} EQU {hdr[k]:05o}B\n' for k in sorted(hdr))
        img, lst, syms, wrote = assemble(name, (f'* symbols of the other parts\n{h}' if h else '') + text)
        if img is not None:
            return img, lst, syms, wrote
        undef = {m.group(1) for e in lst for m in [re.search(r'UNDEFINED SYMBOL (\S+)', e)] if m}
        new = {u for u in undef if u not in hdr and any(u in t for t in tables)}
        if not new:
            fail(f'{name}: ' + '; '.join(lst[:5]))
        for u in new:
            hdr[u] = next(t[u] for t in tables if u in t)
    fail(f'{name}: symbols do not settle')


# 1. the sources are the transcription
for name, args in GEN.items():
    out = os.path.join(TMP, name)
    argv = [T(a) if a.startswith('transcription/') else a for a in args]
    if '--patches' in argv:
        i = argv.index('--patches') + 1
        argv[i] = os.path.join(TMP, argv[i])
    p = subprocess.run([sys.executable, '-I', '-B', T('tools/gen_asm.py'), *argv[:3], out, *argv[3:]],
                       capture_output=True, text=True, cwd=HERE)
    if p.returncode:
        fail(f'gen_asm {name}: {p.stderr}')
    for f in [out] + ([argv[argv.index('--patches') + 1]] if '--patches' in argv else []):
        if read(f) != read(T('src', os.path.basename(f))):
            fail(f'src/{os.path.basename(f)} is not what transcription/ gives (run tools/gen_asm.py again)')
print('sources: src/core.asm, src/math*.asm, src/strings*.asm are the transcription')


def assemble_program(tag, head, files, *tables):
    """Assemble a program's files (each with head); symbols missing in one come from the others or the tables.
    Returns [(file, (image, listing, symbols, written))]."""
    texts = [(f, head + read(T('src', f))) for f in files]
    known = {}
    for rnd in range(3):   # sizes never depend on symbols: settle the cross references in a few rounds
        out = []
        last = (ZERO,) if rnd < 2 else ()
        for f, text in texts:
            others = {k: v for k, v in known.items() if k[0] != f}
            flat = {}
            for (g, s), v in others.items():
                flat.setdefault(s, v)
            out.append((f, assemble_with(f'{tag}-{f}', text, flat, *tables, *last)))
            for s, v in out[-1][1][2].items():
                known[(f, s)] = v
    return out


class Zero(dict):
    """The last resort while cross references settle: any symbol is 0 (only in the first rounds)."""
    def __contains__(self, k):
        return True

    def __getitem__(self, k):
        return 0


ZERO = Zero()

# 2. as printed
printed = read(T('src/layout-printed.asm'))
for prog, (tsv, files) in PROGRAMS.items():
    parts = assemble_program('printed', printed, files)
    img = {}
    for f, (im, lst, syms, wrote) in parts:
        img.update((a, im[a]) for a in wrote)
    n = bad = 0
    for r in csv.DictReader(open(T(tsv)), delimiter='\t'):
        pg, o = r['addr'].split()
        a = int(pg, 8) * 256 + int(o, 8)
        for i, x in enumerate(r['bytes'].split()):
            if x == 'XXX':
                continue
            n += 1
            if img.get(a + i) != int(x, 8):
                bad += 1
                print(f'  {prog}: {pg} {(a + i) & 255:03o} printed {x}')
    if bad:
        fail(f'{prog}: {bad} of {n} printed bytes differ')
    print(f'as printed: {prog}: {n} printed bytes, all equal')

# 3. the Micral N build
layout = read(T('src/layout-micral-n.asm'))
stub = 'USROUT   EQU 0\nUSRIN    EQU 0\nSAVE     EQU 0\nLOAD     EQU 0\n'
_, _, core0, _ = assemble('core0', layout + stub + read(T('src/core.asm')))
glue = assemble_with('glue', read(T('src/glue-micral-n.asm')), core0)
if max(glue[3]) > 0o377:
    fail('the glue does not fit in page 00')
core = assemble_with('core', layout + read(T('src/core.asm')), glue[2])
if core[2]['UDEFX'] != core[2]['FAERR']:
    fail('layout: UDEFX is not FAERR')
math = assemble_program('micral', layout, PROGRAMS['math'][1], core[2])
strings = assemble_program('micral', layout, PROGRAMS['strings'][1], core[2])
symbols = lambda prog: {k: v for f, x in prog for k, v in x[2].items()}
for k in ('UDF1', 'UDF2', 'UDF3', 'UDF4'):
    if symbols(math)[k] != core[2]['FAERR']:
        fail(f'layout: {k} is not FAERR')
fixes = []
for f in sorted(glob.glob(T('src/fixes/*.asm'))):
    base = os.path.basename(f)
    tables = (symbols(strings), core[2]) if base.startswith('S') else (core[2],)
    fixes.append((base, assemble_with(base, read(f), *tables)))

COREPAGES = set(range(0o01, 0o33)) | {0o55, 0o56}
parts = ([('src/glue-micral-n.asm', glue, 'glue'), ('src/core.asm', core, 'core')]
         + [('src/' + f, x, 'supplement') for f, x in math + strings] + [('src/fixes/' + b, x, 'fix') for b, x in fixes])


def overlay(parts):
    image, owner, log = bytearray(16384), [None] * 16384, []
    for name, (img, lst, syms, wrote), kind in parts:
        for a in sorted(wrote):
            if a >= 16384:
                fail(f'{name} writes {a:05o}, past 16 K')
            prev = owner[a]
            if prev is not None:
                ok = kind == 'fix' or (kind == 'supplement' and prev == 'src/core.asm' and a >> 8 in COREPAGES
                                       and name.endswith('-patches.asm'))
                if not ok:
                    fail(f'{name} overwrites {a >> 8:02o} {a & 255:03o} of {prev}')
                if image[a] != img[a]:
                    log.append(f'{a >> 8:02o} {a & 255:03o}  {image[a]:03o} -> {img[a]:03o}  {name} (over {prev})')
            elif kind == 'fix':
                log.append(f'{a >> 8:02o} {a & 255:03o}  ... -> {img[a]:03o}  {name} (free byte)')
            image[a], owner[a] = img[a], name
    return image, owner, log


image, owner, log = overlay(parts)
# the same without the corrections: the program as printed in 1976-77 (with the glue), for the book's own runs
printed_image = overlay([x for x in parts if x[2] != 'fix'])[0]
with open(os.path.join(OUT, 'scelbal-as-printed.bin'), 'wb') as f:
    f.write(printed_image)
with open(os.path.join(OUT, 'scelbal.bin'), 'wb') as f:
    f.write(image)
with open(os.path.join(OUT, 'scelbal.lst'), 'w') as f:
    for name, (img, lst, syms, wrote), kind in parts:
        f.write(f'==== {name}\n{lst}\n')
with open(os.path.join(OUT, 'overlay.txt'), 'w') as f:
    f.write('SCELBAL on the Micral N: every byte a later part writes over an earlier one, or a correction writes\n'
            'into free memory (address, old -> new, the part).\n\n' + '\n'.join(log) + '\n')
used = sum(1 for o in owner if o)
print(f'micral n: {used} bytes in {OUT}/scelbal.bin; {len(log)} lines in overlay.txt')
for p in os.listdir(TMP):
    os.remove(os.path.join(TMP, p))
os.rmdir(TMP)
