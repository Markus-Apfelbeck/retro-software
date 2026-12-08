#!/usr/bin/env python3
"""Run the tests on the Micral N harness: python3 tests/run.py MICRAL_RUN BUILD_DIR [TEST...]

MICRAL_RUN is calcsim-native's hosts/micral-run (the Micral N with its TTY coupler); BUILD_DIR holds
scelbal.bin and scelbal-as-printed.bin. A test file (*.test) is a teleprinter session:
  # images: NAME...             the images it must pass on exactly (scelbal, scelbal-as-printed)
  # images within TOL: NAME...  the images on which a number may differ by up to TOL
  # states: N                   how long to run (processor states, default 60 000 000)
  > TEXT                        typed, then CR (^C alone is CONTROL/C)
  >> TEXT                       from the paper-tape reader, then CR LF
  = TEXT                        an output line, exactly (trailing blanks ignored)
  ~ NUMBER                      an output line holding just this number
The expected lines must appear in the printed output in this order; other lines may come between.
The teleprinter ignores the eighth bit and prints no control characters, so neither does the comparison.
"""
import glob, json, os, re, subprocess, sys

micral, build = sys.argv[1], sys.argv[2]
tests = sys.argv[3:] or sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), '*.test')))


def parse(path):
    t = {'images': [], 'tol': {}, 'states': 60_000_000, 'tty': '', 'expect': []}
    for ln in open(path):
        ln = ln.rstrip('\n')
        m = re.match(r'# images within ([0-9.E-]+): (.*)', ln)
        if m:
            for n in m.group(2).split():
                t['tol'][n] = float(m.group(1))
        elif ln.startswith('# images: '):
            t['images'] += ln[10:].split()
        elif ln.startswith('# states: '):
            t['states'] = int(ln[10:])
        elif ln.startswith('>> '):
            t['tty'] += ln[3:] + '\r\n'
        elif ln.startswith('> '):
            t['tty'] += ('\x03' if ln[2:] == '^C' else ln[2:] + '\r')
        elif ln[:2] in ('= ', '~ '):
            t['expect'].append((ln[0], ln[2:].rstrip()))
    return t


def printed(tty):
    lines = []
    for ln in re.split(r'\r\n|\n|\r', tty):
        ln = ''.join(c for c in ln if c >= ' ').rstrip()
        if ln:
            lines.append(ln)
    return lines


def num(s):
    try:
        return float(s)
    except ValueError:
        return None


def same(kind, want, got, tol):
    if kind == '~':
        v = num(got.strip())
        return v is not None and abs(v - float(want)) <= tol
    if tol == 0:
        return got == want
    a, b = want.split(), got.split()
    if len(a) != len(b):
        return False
    for x, y in zip(a, b):
        p, q = re.match(r'(.*?)(-?[0-9.]+)$', x), re.match(r'(.*?)(-?[0-9.]+)$', y)
        if x != y and not (p and q and p.group(1) == q.group(1) and num(p.group(2)) is not None
                           and num(q.group(2)) is not None and abs(num(p.group(2)) - num(q.group(2))) <= tol):
            return False
    return True


fails = 0
for path in tests:
    t = parse(path)
    for image in t['images'] + list(t['tol']):
        tol = t['tol'].get(image, 0.0)
        p = subprocess.run([micral, os.path.join(build, image + '.bin'), '--fast-tty', '--json', '--max-states',
                            str(t['states']), '--tty-in', t['tty']], capture_output=True, text=True, timeout=600)
        out = printed(json.loads(p.stdout)['tty'])
        i = 0
        for kind, want in t['expect']:
            while i < len(out) and not same(kind, want, out[i], tol):
                i += 1
            if i == len(out):
                print(f'FAIL {os.path.basename(path)} on {image}: no line {kind} {want!r} (in order)')
                for ln in out[-12:]:
                    print('   |', ln)
                fails += 1
                break
            i += 1
        else:
            print(f'ok   {os.path.basename(path)} on {image}' + (f' (within {tol:g})' if tol else ''))
sys.exit(1 if fails else 0)
