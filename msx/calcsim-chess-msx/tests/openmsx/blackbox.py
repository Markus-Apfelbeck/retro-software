#!/usr/bin/env python3
"""blackbox.py - CalcSim Chess MSX's mouse and status line, played in openMSX used as a black box.

Written for 2026.3 revision 5 (18 Dec 2026) after a report from real machines (a turbo R FS-A1ST with a PS/2 mouse
adapter, and an original MSX mouse): White could not castle by dragging the king, and the status line ran out of
its box. The script starts the cartridge on an emulated FS-A1ST, plays each case and checks the result in the
machine's memory and video memory, never in a screenshot: openMSX's offscreen screenshots lag behind the machine
by whole seconds when it runs unthrottled, while its VRAM is exact.

  mouse cases   the game set to two players (SHIFT+F4), the opening played by mouse clicks, then castling (both
                sides, both colours, by clicks and by drags, with the board turned or not), a drag onto rank 1 that
                is not castling, and a second click that puts a piece back. Each move must add one ply to the
                game and leave the moving piece on its target; the put-back must leave nothing selected.
  status cases  the depth and the computer's last move written into the program's status fields (THDEP, THMV),
                the line redrawn (a piece selected, then ESC), and the hint's line in Japanese. The status box's
                last 4 pixels on the right must hold no ink: up to revision 4 the text ran into the edge and was
                cut off there.

How the mouse is driven: a breakpoint on the instruction after MSPOLL's CALL MSREAD sets A (the buttons), D and E
(the motion, as minus counts) as an MSX mouse in port 1 delivers them (one count is 2 pixels across and 1 down),
steering the pointer to the centre of the square asked for. Everything after MSREAD is the program's own code.

Needs openMSX (20.0 measured) with the Panasonic FS-A1ST's system ROMs in its user directory (OPENMSX_HOME), and
the built cartridge (../../build.sh). Not run in CI: the machine's ROMs are not part of this repository.

  python3 blackbox.py [--rom R] [--sym S] [--out DIR] [--jobs N] [--only SUBSTRING]
Exit status 0 when every case holds; each case leaves its Tcl script and log in DIR.
"""
import argparse
import concurrent.futures
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOP = os.path.normpath(os.path.join(HERE, '..', '..'))

OPENINGS = {   # played by clicks, two players
    'report': 'e2-e4 c7-c5 d2-d3 d7-d5 f1-e2 e7-e5 g1-f3 b8-c6',   # the reported position, White to move
    'kside': 'e2-e4 e7-e5 g1-f3 g8-f6 f1-c4 f8-c5',
    'qside': 'd2-d4 d7-d5 b1-c3 b8-c6 c1-f4 c8-f5 d1-d2 d8-d7',
    'none': '',
}

# name, opening, board turned (F3), steps: ('c' clicks | 'd' drag, from, to) or ('putback', square)
MOUSE_CASES = [
    ('O-O by drag, the reported position', 'report', False, [('d', 'e1', 'g1')]),
    ('O-O by clicks, the reported position', 'report', False, [('c', 'e1', 'g1')]),
    ('O-O both sides by drag, board turned', 'kside', True, [('d', 'e1', 'g1'), ('d', 'e8', 'g8')]),
    ('O-O both sides by clicks', 'kside', False, [('c', 'e1', 'g1'), ('c', 'e8', 'g8')]),
    ('O-O-O both sides by drag', 'qside', False, [('d', 'e1', 'c1'), ('d', 'e8', 'c8')]),
    ('O-O-O both sides by clicks, board turned', 'qside', True, [('c', 'e1', 'c1'), ('c', 'e8', 'c8')]),
    ('a drag onto rank 1, not castling (Bc4-f1)', 'kside', False, [('d', 'c4', 'f1')]),
    ('a second click puts the piece back (e2)', 'none', False, [('putback', 'e2')]),
    ('a second click puts the piece back (d7, Black)', 'none', False, [('c', 'e2', 'e4'), ('putback', 'd7')]),
]

# name, language key (1 English, 2 German, 3 Japanese), THDEP, THMV bytes (figurines 81h queen, 84h knight); None:
# the hint's line ('?') instead
STATUS_CASES = [
    ('EN depth 12, e5', '1', 12, b'e5'),
    ('EN depth 12, Nbxd7+', '1', 12, b'\x84bxd7+'),
    ('EN depth 5, Nbxd7+', '1', 5, b'\x84bxd7+'),
    ('DE depth 12, Sf3', '2', 12, b'\x84f3'),
    ('DE depth 5, Sbxd7+', '2', 5, b'\x84bxd7+'),
    ('DE depth 12, Dh4xe1+', '2', 12, b'\x81h4xe1+'),
    ('DE an illegal move', '2', None, 'illegal'),
    ('JA the hint', '3', None, 'hint'),
]


def symbols(path):
    sym = {}
    for line in open(path):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU':
            sym[p[0].rstrip(':')] = int(p[2], 16)
    return sym


def sq(name):
    return (int(name[1]) - 1) * 8 + 'abcdefgh'.index(name[0])


def sq88(s):
    return ((s >> 3) << 4) | (s & 7)


class Script:
    """the Tcl script of one case: a timeline of commands in emulated seconds"""

    def __init__(self, sym, log, lang_key):
        self.sym, self.t, self.lines = sym, 0.0, []
        S = lambda n: '0x%04X' % sym[n]
        self.head = f'''set throttle off
proc lg {{s}} {{ set f [open {{{log}}} a]; puts $f $s; close $f }}
proc rb {{a}} {{ debug read memory $a }}
proc w16 {{a}} {{ expr {{[rb $a] + 256*[rb [expr {{$a+1}}]]}} }}
set ::tx -1; set ::ty -1; set ::mb 0
proc mspoll {{}} {{
  set dx 0; set dy 0
  if {{$::tx >= 0}} {{
    set dx [expr {{($::tx - [w16 {S('MSX')}]) / 2}}]
    set dy [expr {{$::ty - [rb {S('MSY')}]}}]
    if {{$dx > 40}} {{set dx 40}}; if {{$dx < -40}} {{set dx -40}}
    if {{$dy > 40}} {{set dy 40}}; if {{$dy < -40}} {{set dy -40}}
  }}
  reg a $::mb; reg d [expr {{(-$dx) & 255}}]; reg e [expr {{(-$dy) & 255}}]
}}
proc state {{k}} {{
  binary scan [debug read_block memory {S('E_BRD')} 128] H* brd
  lg "STATE $k gply=[w16 {S('GPLY')}] selsq=[rb {S('SELSQ')}] stm=[rb {S('E_STM')}] flip=[rb {S('FLIP')}] brd=$brd"
}}
proc box {{k}} {{
  set ink {{}}
  for {{set y {sym['L_P_STATY']}}} {{$y < {sym['L_P_STATY'] + 16}}} {{incr y}} {{
    binary scan [debug read_block VRAM [expr {{$y * 256 + ({sym['L_PX'] + sym['L_PW']} - 4) / 2}}] 2] H* h
    lappend ink $h
  }}
  lg "BOX $k paper={sym['C_DARK']:x} edge=[join $ink ,]"
}}
proc key {{t row mask}} {{ after time $t "keymatrixdown $row $mask"; after time [expr {{$t + 0.12}}] "keymatrixup $row $mask" }}
proc goto {{s}} {{
  set f [expr {{$s % 8}}]; set r [expr {{$s / 8}}]
  if {{[rb {S('FLIP')}]}} {{ set f [expr {{7 - $f}}] }} else {{ set r [expr {{7 - $r}}] }}
  set ::tx [expr {{{sym['L_BX']} + {sym['L_SQW']} * $f + {sym['L_SQW']} / 2}}]
  set ::ty [expr {{{sym['L_BY']} + {sym['L_SQH']} * $r + {sym['L_SQH']} / 2}}]
}}
'''
        # the title comes about 13 s after power-on on the FS-A1ST; its language key, RETURN, then the game
        self.t = 15.0
        self.at(1.0, f'key 0 0 {1 << int(lang_key):#04x}')
        self.at(8.0, 'key 0 7 0x80')
        self.at(1.0, f"debug set_bp {sym['MSPOLL'] + 3:#06x} {{}} mspoll")

    def at(self, dt, cmd):
        self.lines.append(f'after time {self.t:.2f} {{{cmd}}}')
        self.t += dt

    def press(self, s):
        self.at(0.6, f'goto {s}')
        self.at(0.3, 'set ::mb 1')

    def release(self, dt=0.6):
        self.at(dt, 'set ::mb 0')

    def click(self, s):
        self.press(s)
        self.release()

    def clicks(self, a, b):
        self.click(a)
        self.press(b)
        self.release(1.5)

    def drag(self, a, b):
        self.press(a)
        self.at(0.5, f'goto {b}')
        self.release(1.5)

    def text(self):
        return self.head + '\n'.join(self.lines) + f'\nafter time {self.t + 0.5:.2f} {{exit}}\n'


def run(case_id, tcl, rom, out, timeout=400):
    path = os.path.join(out, f'{case_id}.tcl')
    open(path, 'w').write(tcl)
    env = dict(os.environ, SDL_VIDEODRIVER='offscreen')
    with open(os.path.join(out, f'{case_id}.out'), 'w') as o:
        subprocess.run(['timeout', str(timeout), 'openmsx', '-machine', 'Panasonic_FS-A1ST', '-cart', rom,
                        '-romtype', 'ASCII8', '-script', path], env=env, stdout=o, stderr=subprocess.STDOUT)


def parse(log):
    states, boxes = {}, {}
    if not os.path.exists(log):
        return states, boxes
    for line in open(log):
        p = line.split()
        if p[0] == 'STATE':
            d = dict(kv.split('=') for kv in p[2:])
            d['brd'] = bytes.fromhex(d['brd'])
            states[p[1]] = d
        elif p[0] == 'BOX':
            d = dict(kv.split('=') for kv in p[2:])
            boxes[p[1]] = d
    return states, boxes


def mouse_case(n, case, sym, rom, out):
    name, opening, turned, steps = case
    cid = f'mouse{n}'
    log = os.path.join(out, f'{cid}.log')
    if os.path.exists(log):
        os.remove(log)
    s = Script(sym, log, '2')
    s.at(1.5, 'keymatrixdown 6 0x01; after time 0.05 {key 0 7 0x01}; after time 0.4 {keymatrixup 6 0x01}')  # F9
    for mv in OPENINGS[opening].split():
        a, b = mv.split('-')
        s.clicks(sq(a), sq(b))
    if turned:
        s.at(1.5, 'key 0 6 0x80')                                                               # F3
    for i, st in enumerate(steps):
        s.at(0.3, f'state before{i}')
        if st[0] == 'putback':
            s.click(sq(st[1]))
            s.at(0.3, f'state picked{i}')
            s.click(sq(st[1]))
            s.at(0.5, 'set ::x 0')
        elif st[0] == 'c':
            s.clicks(sq(st[1]), sq(st[2]))
        else:
            s.drag(sq(st[1]), sq(st[2]))
        s.at(0.3, f'state after{i}')
    run(cid, s.text(), rom, out)
    states, _ = parse(log)
    errors = []
    for i, st in enumerate(steps):
        b, a = states.get(f'before{i}'), states.get(f'after{i}')
        if not b or not a:
            errors.append(f'step {i}: no state logged')
            continue
        if st[0] == 'putback':
            p = states.get(f'picked{i}')
            if not p or int(p['selsq']) != sq(st[1]):
                errors.append(f'{st[1]}: the first click did not pick the piece up')
            if int(a['selsq']) != 255:
                errors.append(f'{st[1]}: still selected after the second click (selsq {a["selsq"]})')
            continue
        f, t = sq88(sq(st[1])), sq88(sq(st[2]))
        if int(a['gply']) != int(b['gply']) + 1:
            errors.append(f'{st[1]}-{st[2]}: no move played (plies {b["gply"]} -> {a["gply"]})')
        elif a['brd'][t] != b['brd'][f] or a['brd'][f] != 0:
            errors.append(f'{st[1]}-{st[2]}: the piece is not on its target')
    return name, errors


def status_case(n, case, sym, rom, out):
    name, lang, depth, move = case
    cid = f'status{n}'
    log = os.path.join(out, f'{cid}.log')
    if os.path.exists(log):
        os.remove(log)
    s = Script(sym, log, lang)
    s.at(1.5, 'keymatrixdown 6 0x01; after time 0.05 {key 0 7 0x01}; after time 0.4 {keymatrixup 6 0x01}')  # F9
    if move == 'hint':
        s.at(6.0, 'key 0 2 0x10')                       # '?': the hint, its line in the status box
    elif move == 'illegal':
        s.click(sq('e1'))
        s.press(sq('e3'))                               # the king to e3: the illegal move's line
        s.release(1.0)
    else:
        s.click(sq('e2'))                               # a piece selected, so that ESC redraws the status line
        pokes = [(sym['THDEP'], depth)] + [(sym['THMV'] + i, c) for i, c in enumerate(move + b'\0')]
        s.at(0.2, '; '.join(f'debug write memory {a:#06x} {v:#04x}' for a, v in pokes))
        s.at(1.0, 'key 0 7 0x04')                       # ESC
    s.at(0.3, 'box line')
    run(cid, s.text(), rom, out)
    _, boxes = parse(log)
    b = boxes.get('line')
    if not b:
        return name, ['no status box logged']
    paper = b['paper'] * 4
    edge = b['edge'].split(',')
    inked = [r for r, h in enumerate(edge) if h != paper]
    return name, [f'ink in the box\'s last 4 pixels on rows {inked}'] if inked else []


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--rom', default=os.path.join(TOP, 'build', 'calcsim-chess-msx-2026.4-r2.rom'))
    ap.add_argument('--sym', default=os.path.join(TOP, 'program', 'build', 'cart', 'ui.sym'))
    ap.add_argument('--out', default=None)
    ap.add_argument('--jobs', type=int, default=6)
    ap.add_argument('--only', default='')
    a = ap.parse_args()
    out = a.out or tempfile.mkdtemp(prefix='chess-msx-blackbox-')
    os.makedirs(out, exist_ok=True)
    sym = symbols(a.sym)
    work = [(mouse_case, n, c) for n, c in enumerate(MOUSE_CASES)] + \
           [(status_case, n, c) for n, c in enumerate(STATUS_CASES)]
    work = [w for w in work if a.only in w[2][0]]
    failed = 0
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as ex:
        for name, errors in ex.map(lambda w: w[0](w[1], w[2], sym, a.rom, out), work):
            print(('ok    ' if not errors else 'FAIL  ') + name + ''.join('\n      ' + e for e in errors))
            failed += bool(errors)
    print(f'{len(work) - failed} of {len(work)} cases hold; scripts and logs in {out}')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
