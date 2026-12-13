#!/usr/bin/env python3
"""memmap: the build-time memory-map check (after LEO5-cap4: T0STMP's run copy at $03B8 lay under TABGEN's G16ADL/G16ADH,
$03B6-$03CD, and .ret's jsr T0SKEY ran table bytes; no check compared the two placements).
Reads tools/memmap.txt (the declared ranges, their live times and the declared overlaps) and the build's .sym and .prg;
fails (exit 1) on any overlap of two ranges live at the same time that is not declared with "share", on an overlap of two
load-image segments, on a non-zero PRG byte outside every load segment, and on a declaration it cannot evaluate.
usage: memmap.py BUILD/TARGET (without .sym/.prg) [MAPFILE]   prints the map with -v"""
import fnmatch, os, re, sys

RUN = ('res', 'search', 'ui')


def live_together(a, b):
    """True if ranges of times a and b can be live at once (start is checked separately)."""
    if 'start' in (a, b):
        return False
    if a == 'res' or b == 'res':
        return True
    if a == 'search' or b == 'search':
        return a == b
    if a == 'ui' or b == 'ui':
        return True
    return a == b                                  # ui:X with ui:X only


def load_sym(path):
    s = {}
    for l in open(path):
        w = l.split(';')[0].replace('=', ' ').split()
        if len(w) >= 2:
            v = w[1]
            try:
                s[w[0]] = int(v[1:], 16) if v.startswith('$') else int(v)
            except ValueError:
                pass
    return s


class Undef(dict):
    def __missing__(self, k):
        raise NameError(k)


def ev(expr, sym, strict):
    e = re.sub(r'\$([0-9a-fA-F]+)', r'0x\1', expr)
    env = Undef(sym) if strict else dict(sym)
    env['has'] = lambda n: n in sym
    if not strict:
        class Z(dict):
            def __missing__(self, k):
                return 0
        z = Z(env)
        return eval(e, {'__builtins__': {}}, z)
    return eval(e, {'__builtins__': {}}, env)


def parse(mapfile):
    regions, loads, shares = [], [], []
    for n, l in enumerate(open(mapfile), 1):
        l = l.split('#')[0].strip()
        if not l:
            continue
        cond = '1'
        if ' when ' in l:
            l, cond = l.split(' when ', 1)
        w = l.split()
        if w[0] == 'region':
            main = 'main' in w[5:]
            regions.append(dict(name=w[1], start=w[2], end=w[3], time=w[4], main=main, cond=cond, line=n))
            assert w[4] in RUN + ('start',) or w[4].startswith('ui:'), f'{mapfile}:{n}: time {w[4]}'
        elif w[0] == 'load':
            loads.append(dict(name=w[1], start=w[2], end=w[3], cond=cond, line=n))
        elif w[0] == 'share':
            shares.append((w[1], w[2], ' '.join(w[3:])))
        else:
            raise SystemExit(f'{mapfile}:{n}: unknown line')
    return regions, loads, shares


def resolve(items, sym, what, errs):
    out = []
    for r in items:
        try:
            if not ev(r['cond'], sym, False):
                continue
            a, b = ev(r['start'], sym, True), ev(r['end'], sym, True)
        except Exception as ex:                    # a symbol the declaration needs is missing: the map is stale
            errs.append(f'{what} {r["name"]} (memmap.txt:{r["line"]}): cannot evaluate ({type(ex).__name__}: {ex})')
            continue
        if b < a:
            errs.append(f'{what} {r["name"]}: end ${b:04X} before start ${a:04X}')
            continue
        out.append(dict(r, a=a, b=b))
    return out


def shared(x, y, shares):
    for p, q, _ in shares:
        if (fnmatch.fnmatch(x, p) and fnmatch.fnmatch(y, q)) or (fnmatch.fnmatch(x, q) and fnmatch.fnmatch(y, p)):
            return True
    return False


def check(base, mapfile, verbose=False):
    sym = load_sym(base + '.sym')
    prg = open(base + '.prg', 'rb').read()
    regions, loads, shares = parse(mapfile)
    errs = []
    R = resolve(regions, sym, 'region', errs)
    L = resolve(loads, sym, 'load', errs)
    for i, x in enumerate(R):
        for y in R[i + 1:]:
            if x['a'] < y['b'] and y['a'] < x['b'] and x['a'] < x['b'] and y['a'] < y['b']:
                lo, hi = max(x['a'], y['a']), min(x['b'], y['b']) - 1
                if x['time'] == 'start' or y['time'] == 'start':
                    o = y if x['time'] == 'start' else x
                    if not o['main'] or shared(x['name'], y['name'], shares):
                        continue
                    errs.append(f'OVERLAP {x["name"]} [{x["time"]}] / {y["name"]} [{y["time"]}, written by MAIN]: '
                                f'${lo:04X}-${hi:04X}')
                elif live_together(x['time'], y['time']) and not shared(x['name'], y['name'], shares):
                    errs.append(f'OVERLAP {x["name"]} [{x["time"]}, ${x["a"]:04X}-${x["b"] - 1:04X}] / '
                                f'{y["name"]} [{y["time"]}, ${y["a"]:04X}-${y["b"] - 1:04X}]: ${lo:04X}-${hi:04X}')
    for i, x in enumerate(L):
        for y in L[i + 1:]:
            if x['a'] < y['b'] and y['a'] < x['b'] and x['a'] < x['b'] and y['a'] < y['b']:
                errs.append(f'LOAD OVERLAP {x["name"]} / {y["name"]}: ${max(x["a"], y["a"]):04X}')
    org = prg[0] | prg[1] << 8
    body = prg[2:]
    cov = bytearray(len(body))
    for x in L:
        for ad in range(max(x['a'], org), min(x['b'], org + len(body))):
            cov[ad - org] = 1
    k = 0                                          # a gap between load segments must be an alignment pad: one fill
    while k < len(body):                           # value (0, or ACME's !align fill $EA), ending on a page boundary
        if cov[k]:
            k += 1
            continue
        j = k
        while j < len(body) and not cov[j]:
            j += 1
        vals = set(body[k:j])
        if not (len(vals) == 1 and vals <= {0, 0xea} and ((org + j) & 0xff == 0 or j == len(body))) and vals != {0}:
            errs.append(f'UNDECLARED load-image bytes ${org + k:04X}-${org + j - 1:04X} (not a pad: in no load segment)')
        k = j
    if verbose:
        for x in sorted(R, key=lambda r: (r['a'], r['b'])):
            print(f'  ${x["a"]:04X}-${x["b"] - 1:04X}  {x["time"]:7} {"main" if x["main"] else "    "} {x["name"]}')
    return errs, len(R), len(L)


if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if x != '-v']
    mf = a[1] if len(a) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'memmap.txt')
    errs, nr, nl = check(a[0], mf, '-v' in sys.argv)
    name = os.path.basename(a[0])
    if errs:
        print('\n'.join(f'memmap {name}: {e}' for e in errs))
        print(f'memmap {name}: FAIL ({len(errs)})')
        sys.exit(1)
    print(f'memmap {name}: ok ({nr} ranges, {nl} load segments, no overlap)')
