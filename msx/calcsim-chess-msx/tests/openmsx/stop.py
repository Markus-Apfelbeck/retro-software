#!/usr/bin/env python3
"""stop.py - SPACE at the start of a search, in CalcSim Chess MSX itself on an emulated machine (openMSX, a black box).

Written on 24 Dec 2026 for Xaver IV's speed steps. Their ENG_ABORT writes into the engine's code (SRABT, SRMSK) and THINK
restores both. A stop from the frame interrupt between that restore and the clearing of ABORT was half undone: the
search went on with a RET at SRABT, dropped every score and returned a false mate or win.

The program plays against itself: F1 after every move. In every second search SPACE goes down for one frame. The
program calls the engine at a fixed place in the frame, so the interrupt would nearly always fall behind the engine's
set-up; a delay loop of a wandering length in front of ENG_THINK (in the result block's cells, which the
engine writes only at its end) spreads it over the whole frame. A stop may be taken or, in the set-up, be lost; never half of it.

Wrong is: RET at SRABT with ABORT clear after a search, or a score past 200 pawns that is no mate score. Needs openMSX (20.0
measured) with the machine's system ROMs in its user directory (OPENMSX_HOME), and the cartridge built. Not run in CI.

  python3 stop.py --rom R --sym UI.SYM --engine ENGINE.SYM [--machine M]... [--stops N] [--out DIR]
A finished game is followed by a new one (SHIFT+F2) until N searches were stopped. The set-up is a small part of the frame on the R800 and
more than a third on the Z80: on the engine with the fault 17 and 20 of 60 stops went wrong on the two Z80 machines, 1 and 0
on the two turbo Rs. The Z80 rows carry this test; the turbo R's show that nothing else goes wrong there. Exit status 0
when every machine reached its stops and no search went wrong.
"""
import argparse
import os
import subprocess
import sys
import tempfile

THINK = 0x0112                                  # ENG_THINK in the engine's jump table
LOOPS = {'R800': 17000, 'Z80': 1950}            # turns of the delay loop in one frame, about
MACHINES = ['Philips_NMS_8245', 'Panasonic_FS-A1WSX', 'Panasonic_FS-A1ST', 'Panasonic_FS-A1GT']


def symbols(path):
    sym = {}
    for line in open(path):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU':
            sym[p[0].rstrip(':')] = int(p[2], 16)
    return sym


def script(ui, eng, log, machine, stops):
    loops = LOOPS['R800' if machine.endswith(('ST', 'GT')) else 'Z80']
    ret = f"[rb {eng['SRABT']}]" if 'SRABT' in eng and 'SRMSK' in eng else '0'
    # push af; push bc; ld bc,n; .l: dec bc; ld a,b; or c; jr nz,.l; pop bc; pop af; jp ENG_THINK
    stub = 'F5 C5 01 $lo $hi 0B 78 B1 20 FB C1 F1 C3 12 01'
    return f'''set throttle off
proc lg {{s}} {{ set f [open {{{log}}} a]; puts $f $s; close $f }}
proc rb {{a}} {{ debug read memory $a }}
proc w16 {{a}} {{ expr {{[rb $a] + 256 * [rb [expr {{$a + 1}}]]}} }}
proc key {{t row mask}} {{ after time $t "keymatrixdown $row $mask"; after time [expr {{$t + 0.12}}] "keymatrixup $row $mask" }}
set ::ply 0; set ::n 0; set ::delayed 0; set ::stopped 0; set ::quiet 0; set ::stops 0
proc think {{}} {{
  if {{$::delayed}} {{
    set ::delayed 0; set ::stopped 1; incr ::stops
    keymatrixdown 8 1; after time 0.0175 {{keymatrixup 8 1}}
    return
  }}
  incr ::n; set ::stopped 0
  if {{$::n % 2}} return
  set turns [expr {{1 + $::n * 7919 % {loops}}}]
  set lo [format %02X [expr {{$turns & 255}}]]; set hi [format %02X [expr {{$turns >> 8}}]]
  set a {ui['RESB']}
  foreach b [list {stub}] {{ debug write memory $a [expr 0x$b]; incr a }}
  set ::delayed 1; reg pc {ui['RESB']}
}}
proc watch {{}} {{
  set g [w16 {ui['GPLY']}]
  if {{[rb {ui['THINKF']}]}} {{ set ::quiet 0 }} else {{ incr ::quiet }}
  if {{$g != $::ply && $::quiet}} {{
    set ::ply $g; set ::quiet 0
    binary scan [debug read_block memory {ui['RESB']} 13] H* r
    if {{$g}} {{ lg "PLY $g $r stopped=$::stopped abort=[rb {eng['ABORT']}] code={ret}" }}
    if {{$::stops >= {stops}}} {{ lg END; exit }}
    key 0.7 6 0x20
  }}
  if {{$::quiet > 200}} {{
    lg "OVER $::ply"; set ::quiet 0
    keymatrixdown 6 1; key 0.05 6 0x40; after time 0.4 {{keymatrixup 6 1}}; key 2 6 0x20
  }}
  after time 0.05 watch
}}
after time 17 {{key 0 0 0x02}}
after time 26 {{key 0 7 0x80}}
after time 29 {{debug set_bp {THINK} {{[rb {ui['THINKF']}] == 1}} think; key 0.5 6 0x20; watch}}
'''


def check(machine, a, ui, eng, out):
    base = os.path.join(out, machine)
    log = base + '.log'
    if os.path.exists(log):
        os.remove(log)
    open(base + '.tcl', 'w').write(script(ui, eng, log, machine, a.stops))
    env = dict(os.environ, SDL_VIDEODRIVER='offscreen', SDL_AUDIODRIVER='dummy')
    with open(base + '.out', 'w') as o:
        subprocess.run(['timeout', '-k', '5', '1500', 'openmsx', '-machine', machine, '-cart', a.rom, '-romtype', 'ASCII8',
                        '-script', base + '.tcl'], env=env, stdin=subprocess.DEVNULL, stdout=o, stderr=subprocess.STDOUT)
    lines = [l.split() for l in open(log)] if os.path.exists(log) else []
    searches = [(l[1], bytes.fromhex(l[2]), dict(kv.split('=') for kv in l[3:])) for l in lines if l[0] == 'PLY']
    wrong = []
    for ply, r, f in searches:
        if r[6]:
            continue                            # a book move or an only move: nothing was searched
        score = int.from_bytes(r[3:5], 'little') - 0x8000
        if int(f['abort']) == 0 and int(f['code']) == 0xC9:
            wrong.append(f'half-move {ply}: the stop is half undone (score {score})')
        elif 20000 < abs(score) < 32000:
            wrong.append(f'half-move {ply}: score {score}')
    stops = sum(f['stopped'] == '1' for _, _, f in searches)
    ended = bool(lines) and lines[-1][0] == 'END'
    ok = ended and not wrong
    print(f"{'ok   ' if ok else 'FAIL '} {machine}: {len(searches)} searches, {stops} stopped, {len(wrong)} wrong" + ('' if ended else ', no end'))
    for w in wrong[:5]:
        print('      ' + w)
    return ok


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--rom', required=True)
    ap.add_argument('--sym', required=True, help="the cartridge's ui.sym")
    ap.add_argument('--engine', required=True, help="the engine's .sym")
    ap.add_argument('--machine', action='append')
    ap.add_argument('--stops', type=int, default=60)
    ap.add_argument('--out', default=None)
    a = ap.parse_args()
    out = os.path.abspath(a.out or tempfile.mkdtemp(prefix='chess-msx-stop-'))
    os.makedirs(out, exist_ok=True)
    a.rom = os.path.abspath(a.rom)
    ui, eng = symbols(a.sym), symbols(a.engine)
    results = [check(m, a, ui, eng, out) for m in a.machine or MACHINES]
    print(f'{sum(results)} of {len(results)} machines right; scripts and logs in {out}')
    return 0 if all(results) else 1


if __name__ == '__main__':
    sys.exit(main())
