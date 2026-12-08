#!/usr/bin/env python3
"""Build the Messiah demo (phase 2): the music (tools/build.py's arrangement), the tables
(tools/demo_tables.py), the shared player, the music data and demo.asm in one ACME pass. The result
is a plain binary for $1000 up (build/demo.bin), a PRG (build/demo.prg; start with SYS 16384) and a
PRG that starts with RUN (build/demo-run.prg, a BASIC line at $0801).

    python3 tools/build_demo.py                (run in c64/messiah/demo)
"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# the score code and sources both Messiah demos read (the C64's and the MSX2+'s)
SCORE = os.path.join(HERE, '..', '..', '..', 'shared', 'messiah-score')

# the same build twice gives the same disk: Python's string hashing is pinned for every step
if os.environ.get('PYTHONHASHSEED') != '0':
    os.execvpe(sys.executable, [sys.executable] + sys.argv, {**os.environ, 'PYTHONHASHSEED': '0'})


def main():
    os.chdir(HERE)
    os.makedirs('build', exist_ok=True)
    subprocess.run([sys.executable, 'tools/arrange.py', 'src-nsceaux', 'build/music.asm', '--json', 'build/arrangement.json'], check=True)
    subprocess.run([sys.executable, 'tools/demo_tables.py', 'build/demo_tables.asm'], check=True)
    # the end credits: the screen (tools/credits.py, the portrait from data/portrait.asm) and the chorale
    # "Ach Herr, lass dein lieb Engelein" (../bach-chorale), quietly: a second copy of the player at $9000
    # with the chorale's music, its master volume scaled to 0.6
    # The credits screen is data/credits.asm, made once by tools/credits.py. Its lettering is drawn with the
    # C64's own character set, which is not in this repository; with C64_CHARGEN set to the character ROM
    # 901225-01 the build makes the screen again and checks that it is data/credits.asm, byte for byte.
    shutil.copyfile('data/credits.asm', 'build/credits.asm')
    if os.environ.get('C64_CHARGEN'):
        subprocess.run([sys.executable, 'tools/credits.py', 'build/credits-again.asm'], check=True)
        if open('build/credits-again.asm', 'rb').read() != open('data/credits.asm', 'rb').read():
            sys.exit('credits: tools/credits.py no longer gives data/credits.asm')
        print('credits: made again from the character ROM, the same as data/credits.asm')
    subprocess.run([sys.executable, 'tools/arrange.py', os.path.abspath('build/chorale-music.asm'), '--json',
                    os.path.abspath('build/chorale-arrangement.json')], check=True, cwd='../bach-chorale')
    music = open('build/chorale-music.asm').read()
    head, rest = music.split('volTab\n', 1)
    rows, tail = rest.split('resTab', 1)
    def quiet(line):
        vals = [int(v.strip().lstrip('$'), 16) for v in line.replace('!byte', '').split(',')]
        return '        !byte ' + ','.join(f'${max(3, round(v * 0.6)):02x}' for v in vals)
    rows = '\n'.join(quiet(l) if '!byte' in l else l for l in rows.split('\n'))
    open('build/chorale-quiet.asm', 'w').write(head + 'volTab\n' + rows + 'resTab' + tail)
    open('build/chorale-main.asm', 'w').write('PLAYERORG = $9000\n!source "../sid-player/player.asm"\n!source "build/chorale-quiet.asm"\n')
    subprocess.run(['acme', '-f', 'plain', '-o', 'build/chorale.bin', '-r', 'build/chorale.lst', '--vicelabels',
                    'build/chorale.labels', 'build/chorale-main.asm'], check=True)
    lab = {l.split()[2].lstrip('.'): l.split()[1][2:] for l in open('build/chorale.labels') if l.startswith('al ')}
    open('build/chorale-syms.asm', 'w').write(f'CHINIT = $9000\nCHPLAY = $9003\nCHDONE = ${lab["done"]}\n')
    # the suite's movements (tools/pieces.py): each its player at $1000 and its data (header at $6000, music at
    # $6200); For unto us is also inside the main program
    sys.path.insert(0, 'tools')
    import pieces
    suite = os.path.join('..', 'suite')
    # the movements' event lists, from the shared score code (shared/messiah-score/demo-score/events.py) and
    # Sceaux's sources, unless SUITE_EVENTS names a folder that holds them already
    events = os.environ.get('SUITE_EVENTS')
    if not events:
        events = os.path.abspath('build/events')
        os.makedirs(events, exist_ok=True)
        for name, src in (('glory', 'ASchorus'), ('rejoice', 'ATairSoprano')):
            subprocess.run([sys.executable, os.path.join(SCORE, 'demo-score', 'events.py'), name,
                            os.path.join(SCORE, 'src-nsceaux', src), os.path.join(events, f'{name}.json')],
                           check=True, stdout=subprocess.DEVNULL)
    subprocess.run([sys.executable, 'tools/build.py', '--out', os.path.abspath('build/pifa.sid')], check=True,
                   cwd='../pifa', stdout=subprocess.DEVNULL)
    shutil.copy('../pifa/build/music.asm', 'build/pifa-music.asm')
    for name in ('glory', 'rejoice'):
        subprocess.run([sys.executable, 'tools/sid_arrange.py', name, os.path.join(events, f'{name}.json'),
                        os.path.abspath(f'build/{name}-music.asm')], check=True, cwd=suite, stdout=subprocess.DEVNULL)
    shutil.copy('build/music.asm', 'build/unto-music.asm')
    files = {}
    for name in pieces.ORDER:
        open(f'build/{name}-header.asm', 'w').write(pieces.header_asm(name))
        open(f'build/{name}-main.asm', 'w').write(f'!source "../sid-player/player.asm"\n!source "build/{name}-header.asm"\n'
                                                  f'!source "build/{name}-music.asm"\n')
        acme(f'build/{name}-main.asm', f'build/{name}.bin', f'build/{name}.labels')
        body = open(f'build/{name}.bin', 'rb').read()
        lab = labels(f'build/{name}.labels')
        pend = lab['playerEnd']
        assert pend <= 0x6000 and len(body) + 0x1000 <= 0xc000, (name, hex(pend), hex(len(body) + 0x1000))
        short = 'rejoice' if name == 'rejoice' else name
        files[f'{short}.p'] = (0x1000, body[:pend - 0x1000])
        files[f'{short}.d'] = (0x6000, body[0x5000:])
    # the credits, after the last movement: their screen ($8c00), the chorale's player ($9000), the bitmap ($a000)
    open('build/credits-main.asm', 'w').write('!source "build/credits.asm"\n        * = $9000\n!binary "build/chorale.bin"\n')
    acme('build/credits-main.asm', 'build/credits.bin', None)
    files['credits'] = (0x8c00, open('build/credits.bin', 'rb').read())
    # the main program: the loader ($0c00), For unto us' player ($1000), the engine and its tables, For unto
    # us' header and music ($6000)
    subprocess.run([sys.executable, 'tools/halfcols.py', 'build/halfcols.asm'], check=True)
    open('build/demo-main.asm', 'w').write('!source "build/chorale-syms.asm"\n        * = $0c00\n!source "loader.asm"\n'
                                           '!source "../sid-player/player.asm"\n'
                                           '!source "build/demo_tables.asm"\n!source "demo.asm"\n'
                                           '!source "build/halfcols.asm"\n'
                                           '!source "build/unto-header.asm"\n!source "build/unto-music.asm"\n')
    acme('build/demo-main.asm', 'build/demo.bin', 'build/demo.labels', listing='build/demo.lst')
    body = open('build/demo.bin', 'rb').read()
    assert 0x0c00 + len(body) <= 0x8c00, hex(0x0c00 + len(body))
    open('build/demo.prg', 'wb').write(bytes([0x00, 0x0c]) + body)
    # a PRG that starts itself with RUN: a BASIC line at $0801 (10 SYS16384), zeros up to $0bff, then the
    # program from $0c00
    stub = bytes([0x0c, 0x08, 0x0a, 0x00, 0x9e]) + b'16384' + bytes([0, 0, 0])
    pad = bytes(0x0c00 - 0x0801 - len(stub))
    open('build/demo-run.prg', 'wb').write(bytes([0x01, 0x08]) + stub + pad + body)
    for f, (addr, data) in files.items():
        open(f'build/part-{f}.prg', 'wb').write(bytes([addr & 0xff, addr >> 8]) + data)
    # the disk: the main program first (LOAD"*",8,1), then the parts the loader asks for by name
    if os.path.exists('build/messiah.d64'):
        os.remove('build/messiah.d64')
    args = ['c1541', '-format', 'messiah suite,26', 'd64', 'build/messiah.d64', '-write', 'build/demo-run.prg', 'messiah']
    for f in files:
        args += ['-write', f'build/part-{f}.prg', f]
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL)
    print(f'build/demo.bin: {len(body)} bytes at $0c00-${0x0c00 + len(body) - 1:04x}; parts: '
          + ', '.join(f'{f} ${a:04x}+{len(d)}' for f, (a, d) in files.items()) + '; build/messiah.d64')


def acme(src, out, lab, listing=None):
    args = ['acme', '-f', 'plain', '-o', out]
    if listing:
        args += ['-r', listing]
    if lab:
        args += ['--vicelabels', lab]
    r = subprocess.run(args + [src], check=True, capture_output=True, text=True)
    # a warning is an error here: "segment starts inside another one" meant the tables had grown into
    # the restart code (23 Nov 2026), and the build looked fine
    if 'Warning' in r.stdout + r.stderr:
        sys.exit('acme: ' + (r.stdout + r.stderr).strip())


def labels(path):
    return {l.split()[2].lstrip('.'): int(l.split()[1][2:], 16) for l in open(path) if l.startswith('al ')}


if __name__ == '__main__':
    main()
