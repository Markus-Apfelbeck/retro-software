#!/usr/bin/env python3
"""screen.py COCOSCREEN BUILD [ROM]: the program on the emulated Color Computer 3, with keys typed into it.

Every case runs on both processors: a set position, moves typed for both sides, and the end that the program must announce. The
reference engine referees: it plays the same moves and must see the same end and the same final position. ROM is the machine's own
ROM; without it the stand-in of asm/standin.asm starts the cartridge."""
import os
import re
import subprocess
import sys

ENDS = {0: '* unfinished', 1: '1/2-1/2 stalemate', 2: '1-0 mate', 3: '0-1 mate', 4: '1/2-1/2 fifty moves', 5: '1/2-1/2 repetition',
        6: '1/2-1/2 dead material'}
FORMS = (('coco0', '6809'), ('coco1', '6309'))
BY_HAND = [  # what, position (empty: the start), moves for both sides, the end
    ('stalemate', '7k/5Q2/8/6K1/8/8/8/8 w - - 0 1', 'g5g6', 1),
    ('White mates', '7k/8/5K2/8/8/8/8/6Q1 w - - 0 1', 'g1g7', 2),
    ('Black mates', '', 'f2f3 e7e5 g2g4 d8h4', 3),
    ('fifty moves', '7k/8/8/8/8/8/R7/K7 w - - 98 80', 'a2b2 h8g8', 4),
    ('mate on the hundredth half-move', '7k/8/5K2/8/8/8/8/6Q1 w - - 99 80', 'g1g7', 2),
    ('third time', '', 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8', 5),
    ('dead material', '7k/8/8/8/8/3p4/8/2N1K3 w - - 0 1', 'c1d3', 6),
    ('castling, short and long', 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1', 'e1g1 e8c8', 0),
    ('castling, long and short', 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1', 'e1c1 e8g8', 0),
    ('en passant for both', '4k3/1p6/8/P7/7p/8/6P1/4K3 w - - 0 1', 'g2g4 h4g3 e1e2 b7b5 a5b6', 0),
    ('all promotions', '8/PPPP3k/8/8/8/8/pppp3K/8 w - - 0 1', 'a7a8n a2a1n b7b8b b2b1b c7c8r c2c1r d7d8q d2d1q', 0),
]


def main():
    program, build = os.path.abspath(sys.argv[1]), sys.argv[2]
    rom = os.path.abspath(sys.argv[3]) if len(sys.argv) > 3 else 'standin.rom'
    failures = 0

    def run(form, cpu, *words):
        done = subprocess.run([program, rom, form + '.rom', cpu, *words], cwd=build, capture_output=True, text=True)
        return done.stdout + done.stderr

    def check(what, text, fen, undefined=0):
        """The program's moves, end and board against the referee's."""
        nonlocal failures
        got = {k: v for k, v in re.findall(r'^(moves|said|board) ?(.*)$', text, re.M)}
        referee = subprocess.run([os.path.join(build, 'franz'), 'referee'], input=(fen + '|' if fen else '') + got.get('moves', '?') + '\n',
                                 capture_output=True, text=True).stdout.strip()
        mine = f'{ENDS.get(int(got.get("said", 99)), "?")}\t{got.get("board")}'
        good = mine == referee and f' {undefined} undefined instructions' in text
        failures += not good
        if not good:
            print(f'screen: {what}: the program {mine!r}, the referee {referee!r}\n{text}')
        return good, got.get('moves', '')

    for form, cpu in FORMS:
        good = 0
        for what, fen, moves, end in BY_HAND:
            text = run(form, cpu, *([f'fen={fen}'] if fen else []), 'until=900', 'type=hand', 'until=100', *[f'type={m}' for m in moves.split()],
                       'wait=60', 'moves=yes', 'board=yes')
            ok, played = check(what, text, fen)
            if ok and (played != moves or f'said {end}' not in text):
                failures += 1
                print(f'screen: {what}: played {played}, wanted {moves} and end {end}')
            good += ok
        text = run(form, cpu, 'until=900', 'type=time 1', 'until=100', 'auto=300', 'moves=yes', 'board=yes')
        ok, played = check('a whole game', text, '')
        # A RESET in the middle of a game: it goes on, and the taking back still knows the moves.
        text = run(form, cpu, 'until=900', 'type=hand', 'until=100', 'type=e2e4', 'type=e7e5', 'type=g1f3', 'reset=yes', 'until=900', 'type=b8c6',
                   'type=f1b5', 'type=back', 'until=100', 'wait=30', 'type=g8f6', 'wait=60', 'moves=yes', 'board=yes')
        again, moves = check('RESET', text, '')
        if moves != 'e2e4 e7e5 g1f3 g8f6':
            failures += 1
            again = False
        # Sounds: a move, a capture and a check differ in length; both processors must give the same, "sound" silences them. The
        # palette follows the monitor line, and "tv" changes it.
        text = run(form, cpu, 'monitor=tv', 'until=900', 'type=hand', 'until=100', 'wait=60', 'sound=yes', 'type=e2e4', 'wait=16', 'sound=yes', 'type=d7d5',
                   'wait=60', 'type=e4d5', 'wait=16', 'sound=yes', 'type=d8d5', 'wait=60', 'type=b1c3', 'wait=60', 'type=d5e5', 'wait=16', 'sound=yes',
                   'type=sound', 'wait=60', 'sound=yes', 'type=f1e2', 'wait=16', 'sound=yes', 'peek=TV,1', 'type=tv', 'wait=30', 'peek=TV,1', 'moves=yes',
                   'board=yes')
        check('sound', text, '')
        tones = [(int(a), int(b)) for a, b in re.findall(r'^tone at \d+ ms, (\d+) ms, about (\d+) Hz', text, re.M)]
        display = re.findall(r'^[0-9A-F]{4}: (.*)$', text, re.M)
        wanted = [(40, 656), (70, 500), (100, 875)]
        if len(tones) != 3 or any(abs(a - c) > 20 or abs(b - d) > 40 for (a, b), (c, d) in zip(tones, wanted)) or display != ['01', '00']:
            failures += 1
            print(f'screen: {cpu}: tones {tones}, television {display}')
        # The help page keeps the clocks off the screen and the time on the clock: two seconds on the page, one move.
        text = run(form, cpu, 'until=900', 'type=hand', 'until=100', 'key=F1', 'wait=120', 'peek=HIDDEN,1', 'type=x', 'wait=30', 'type=e2e4',
                   'wait=30', 'peek=CLOCKS,4', 'moves=yes', 'board=yes')
        check('help', text, '')
        hidden, clock = re.findall(r'^[0-9A-F]{4}: (.*)$', text, re.M)
        if hidden != '01' or not 120 <= int(clock.replace(' ', ''), 16) <= 300:
            failures += 1
            print(f'screen: help: hidden {hidden}, White\'s clock {clock}')
        print(f'screen: {cpu}: {good} of {len(BY_HAND)} positions, a game of {len(played.split())} half-moves, RESET {"right" if again else "wrong"}: {moves}')
    for how in ('ill', 'div'):              # only the HD6309 has a trap
        text = run('coco1', '6309', 'until=900', 'type=hand', 'until=100', 'type=e2e4', f'trap={how}', 'wait=30', 'peek=TRAPS,1', 'type=new', 'until=300',
                   'type=hand', 'type=d2d4', 'wait=60', 'moves=yes', 'board=yes')
        ok, moves = check(f'trap {how}', text, '', undefined=1)
        if moves != 'd2d4' or not re.search(r'^[0-9A-F]{4}: 01$', text, re.M):
            failures += 1
            print(f'screen: trap {how}: not caught\n{text}')
        else:
            print(f'screen: trap {how}: caught, and a new game after it')
    return failures != 0


if __name__ == '__main__':
    sys.exit(main())
