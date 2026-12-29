#!/usr/bin/env python3
"""gen_board.py [TITLE [FILE]]: the character set and the tables of the board in characters (program/gfx/board.a, or FILE beside it), made from the drawings.

The screen is the C64's many-coloured character mode: $D021 white, $D022 orange, $D023 brown. A cell whose colour is 0 to 7 has two
colours (white and its own) in eight thin dots a line; one whose colour is 8 to 15 has four (white, orange, brown, its own) in four wide dots.
On the white squares stand the forms of glyph24b.a, thin; on the orange ones the forms drawn below, wide.
Only 232 of the 256 characters can be used: behind $FF3F lie program and vectors. This program counts them and stops above the limit.
The letters are the character ROM's: they are not in the output; MAIN copies them (BDRES, BDREV), and the ten places for the
letters needed only at times are filled by PUTCH (program/board.a).
"""
import re, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); SRC = os.path.join(HERE, '..', 'src', 'program')
TITLE = (sys.argv[1] if len(sys.argv) > 1 else 'LEO VIII.2').ljust(14)
OUT = sys.argv[2] if len(sys.argv) > 2 else 'board.a'
NCH = 232           # characters $F800-$FF3F
NPOOL = 11          # places for letters needed at times
# the pieces on the orange squares: 12 wide dots x 24 lines, pawn, knight, bishop, rook, queen, king; '.' the square, 'O' the piece's colour
ART = '''
............ ............ ............ ............ ............ ............
............ ............ .....OO..... ............ ............ .....O......
............ ............ .....OO..... ............ ............ .....O......
............ ............ ............ ............ .....OO..... ....OOO.....
.....OO..... ....O....... .....OO..... ...O.OO.O... ...O.OO.O... .....O......
....OOOO.... ....OOO..... ....OOO..... ...O.OO.O... ...O....O... .....O......
....OOOO.... ....OOOO.... ....OO.OO... ...OOOOOO... .O...OO...O. ............
....OOOO.... ....OO.OO... ....OO.OO... ...OOOOOO... .O.O.OO.O.O. ..OOO.OOO...
....OOOO.... ...OOOO.O... ...OO.OOO... ...OOOOOO... .OOO.OO.OOO. .OOOO.OOOO..
.....OO..... ...OOOOO.O.. ...OO.OOO... ............ ..OO.OO.OO.. .OOOO.OOOO..
....OOOO.... ..OOOOOO.O.. ...OOOOOO... ....OOOO.... ..OOOOOOOO.. .OOOO.OOOO..
.....OO..... ..OOOOOO.O.. ...OOOOOO... ....OOOO.... ..OOOOOOOO.. .OOOO.OOOO..
.....OO..... ..O.OOOO.O.. ....OOOO.... ....OOOO.... ..OOOOOOOO.. ..OOOOOOO...
....OOOO.... ....OOOOO.O. ............ ....OOOO.... ..OOOOOOOO.. ..OOOOOOO...
....OOOO.... ....OOOOO.O. ...OOOOOO... ....OOOO.... ...OOOOOO... ..OOOOOOO...
....OOOO.... ...OOOOOO.O. ............ ....OOOO.... ............ ............
....OOOO.... ...OOOOOO.O. .....OO..... ....OOOO.... ...OOOOOO... ...OOOOO....
...OOOOOO... ...OOOOOO.O. ............ ............ ...OOOOOO... ...OOOOO....
...OOOOOO... ............ ...OOOOOO... ...OOOOOO... ............ ...OOOOO....
...OOOOOO... ..OOOOOOOO.. ............ ............ ..OOOOOOOO.. ..OOOOOOO...
............ ..OOOOOOOO.. ..OOOOOOOO.. ..OOOOOOOO.. ..OOOOOOOO.. ............
...OOOOOO... ..OOOOOOOO.. ..OOOOOOOO.. ..OOOOOOOO.. ..OOOOOOOO.. .OOOOOOOOO..
...OOOOOO... ..OOOOOOOO.. ..OOOOOOOO.. ..OOOOOOOO.. ..OOOOOOOO.. .OOOOOOOOO..
............ ............ ............ ............ ............ ............
'''
# the frame's letters and figures: 3 wide dots x 7 lines
F3 = {
'1':'.#. ##. .#. .#. .#. .#. ###','2':'### ..# ..# ### #.. #.. ###','3':'### ..# ..# ### ..# ..# ###','4':'#.# #.# #.# ### ..# ..# ..#','5':'### #.. #.. ### ..# ..# ###','6':'### #.. #.. ### #.# #.# ###','7':'### ..# ..# .#. .#. .#. .#.','8':'### #.# #.# ### #.# #.# ###',
'a':'... ... ##. ..# ### #.# ###','b':'#.. #.. ##. #.# #.# #.# ##.','c':'... ... ### #.. #.. #.. ###','d':'..# ..# .## #.# #.# #.# .##','e':'... ... ### #.# ### #.. ###','f':'.## .#. ### .#. .#. .#. .#.','g':'... ### #.# #.# ### ..# ##.','h':'#.. #.. ##. #.# #.# #.# #.#',
'C':'### #.. #.. #.. #.. #.. ###','H':'#.# #.# #.# ### #.# #.# #.#','E':'### #.. #.. ##. #.. #.. ###','S':'### #.. #.. ### ..# ..# ###','L':'#.. #.. #.. #.. #.. #.. ###','O':'### #.# #.# #.# #.# #.# ###','V':'#.# #.# #.# #.# #.# #.# .#.','I':'### .#. .#. .#. .#. .#. ###',' ':'... ... ... ... ... ... ...','.':'... ... ... ... ... ... .#.','X':'#.# #.# #.# .#. #.# #.# #.#'}


def glyphs(name):
    """The bytes of a form file."""
    out = []
    for line in open(os.path.join(SRC, 'gfx', name)):
        m = re.search(r'!byte (.*)', line)
        if m:
            out += [int(x.strip()[1:], 16) for x in m.group(1).split(';')[0].split(',') if x.strip()]
    return out


def texts(name):
    """The texts of a source file, without the comment lines."""
    return [m.group(1) for line in open(os.path.join(SRC, name)) if not line.strip().startswith(';')
            for m in re.finditer(r'!scr "([^"]*)"', line)]


def sc(c):
    """The screen code of a letter in the ROM's second set."""
    o = ord(c)
    return o - 96 if 97 <= o <= 122 else o


def wide(rows):
    """Eight lines of four wide dots: ' ' white, '.' orange, '+' brown, 'O' the cell's own colour."""
    return tuple(sum({' ': 0, '.': 1, '+': 2, 'O': 3}[ch] << (6 - 2 * i) for i, ch in enumerate(row)) for row in rows)


def frame(ch=' ', line=''):
    """A cell of the frame: brown, a letter in its own colour, the white line at its left (L) or top (T)."""
    g = F3[ch].split() + ['...']
    out = []
    for y in range(8):
        row = g[y].replace('.', '+').replace('#', 'O')
        row = 'O+++' if line == 'L' else row + '+'
        out.append('OOOO' if line == 'T' and y == 0 else row)
    return wide(out)


G24 = glyphs('glyph24b.a')
G8 = glyphs('glyph8.a')
rows = [r.split() for r in ART.strip().split('\n')]
assert len(rows) == 24 and all(len(r) == 6 and all(len(c) == 12 for c in r) for r in rows)


def thin(t, form):
    """The nine cells of type t on a white square: form 0 the outline, 1 the full form; 21 lines from line 2 on."""
    b = [[0] * 3 for _ in range(24)]
    for y in range(21):
        b[y + 2] = G24[(t * 3 + form) * 64 + 3 * y:(t * 3 + form) * 64 + 3 * y + 3]
    return [tuple(b[r * 8 + y][c] for y in range(8)) for r in range(3) for c in range(3)]


def orange(t):
    """The nine cells of type t on an orange square."""
    return [wide([rows[8 * r + y][t][4 * c:4 * c + 4] for y in range(8)]) for r in range(3) for c in range(3)]


# ---------------- which letters
MOVES = '0123456789abcdefghx+=#-. '
KEYS = 'F1 Side F5 Lvl? Hint F8 Help'
RES = sorted({sc(c) for c in MOVES + KEYS})                 # always there, on their own codes
REV = [sc(c) for c in '0123456789:> +'] + [0x85]   # white on the clocks' bar, and the king on it
helptexts = texts('helpt.a')
HELP = sorted({sc(c) for s in helptexts for c in s} - set(RES))
NHELP = len(HELP)

# ---------------- the codes
code = {}           # the eight bytes -> code
chset = [None] * NCH
for c in RES:
    chset[c] = 'rom'
code[(0,) * 8] = 0x20


def run(n):
    """The first n free codes in a row, from above the letters' codes."""
    for a in range(91, NCH - n + 1):
        if all(chset[k] is None for k in range(a, a + n)):
            return a
    raise SystemExit('gen_board.py: no room for %d characters in a row' % n)


def put(b, at=None):
    b = tuple(b)
    if b in code and at is None:
        return code[b]
    k = at if at is not None else next((i for i in list(range(91, NCH)) + list(range(91)) if chset[i] is None), None)
    if k is None:
        raise SystemExit('gen_board.py: more than %d characters' % NCH)
    chset[k] = b
    code.setdefault(b, k)
    return k


FG0 = run(6)
for t in range(6):
    put(G8[8 * t:8 * t + 8], FG0 + t)
RV0 = run(len(REV))
for i, c in enumerate(REV):
    chset[RV0 + i] = 'rev' if c < 0x80 else tuple(x ^ 255 for x in G8[8 * (c - 0x80):8 * (c - 0x80) + 8])
TW0 = run(5)


def outline(g):
    """A figurine's outline: the dots that touch an empty one."""
    on = lambda y, x: 0 <= y < 8 and 0 <= x < 8 and g[y] >> (7 - x) & 1
    return [sum(1 << (7 - x) for x in range(8) if on(y, x) and not (on(y - 1, x) and on(y + 1, x) and on(y, x - 1) and on(y, x + 1))) for y in range(8)]


for t in range(5):  # White's captured men stand in outline, as in the bitmap's trays
    put(outline(G8[8 * t:8 * t + 8]), TW0 + t)
MK0 = run(8)
for i in range(8):
    chset[MK0 + i] = 'mark'
PL0 = run(NPOOL)
for i in range(NPOOL):
    chset[PL0 + i] = 'pool'
sq = []             # 13 contents x (orange, white) x 9 cells
for man in range(13):
    t, black = (man - 1) >> 1, (man - 1) & 1
    sq.append([wide(['....'] * 8)] * 9 if man == 0 else orange(t))
    sq.append([(0,) * 8] * 9 if man == 0 else thin(t, black))
HP0 = run(NHELP)    # the first pieces' cells stand in one row: help lends them
sqtab = [put(b) for cells in sq for b in cells]
inrow = [chset[k] for k in range(HP0, HP0 + NHELP)]
assert all(isinstance(b, tuple) for b in inrow), 'help needs a row of piece cells'
left = [put(frame(str(8 - r // 3) if r < 24 and r % 3 == 1 else ' ')) for r in range(25)]     # (no white line here: the figures would run into it)
bottom = [put(frame('abcdefgh'[c // 3] if c % 3 == 1 else ' ', 'T')) for c in range(24)]
right = put(frame(' ', 'L'))
corner = put(frame())
title = [put(frame(c)) for c in TITLE]
for k in left + bottom + [right, corner] + title:
    assert not HP0 <= k < HP0 + NHELP
used = sum(c is not None for c in chset)
always = sum(isinstance(c, tuple) or c in ('rom', 'rev') for c in chset)

# the brackets, set over a corner of a square: six thin or three wide dots long, two lines thick
THIN = [0xfc, 0xfc, 0xc0, 0xc0, 0xc0, 0xc0, 0, 0, 0x3f, 0x3f, 3, 3, 3, 3, 0, 0, 0, 0, 0xc0, 0xc0, 0xc0, 0xc0, 0xfc, 0xfc, 0, 0, 3, 3, 3, 3, 0x3f, 0x3f]
WIDE = [0xfc, 0xfc] + [0xc0] * 4 + [0, 0] + [0x3f, 0x3f] + [3] * 4 + [0, 0] + [0, 0] + [0xc0] * 4 + [0xfc, 0xfc] + [0, 0] + [3] * 4 + [0x3f, 0x3f]
assert THIN == WIDE     # three wide dots are six thin ones: one table for both


def table(name, values, note=''):
    out = []
    for i in range(0, len(values), 24):
        out.append(('%s\t' % name if i == 0 else '\t') + '!byte ' + ', '.join('$%02x' % v for v in values[i:i + 24]) + ('\t; ' + note if note and i == 0 else ''))
    return '\n'.join(out) + '\n'


o = open(os.path.join(SRC, 'gfx', OUT), 'w')
o.write('; generated by tools/gen_board.py: the board in characters. %d of %d characters used, %d of them always there.\n' % (used, NCH, always))
o.write('!if BDPART = 0 {\n')
for n, v, note in (('BDFG', FG0, 'the six figurines'), ('BDRV', RV0, 'white on the bar: 0-9 : > blank + and the king'), ('BDTW', TW0, 'the captured white men in outline: pawn, knight, bishop, rook, queen'), ('BDMK', MK0, 'eight places: the brackets of two squares'),
                   ('BDPL', PL0, 'the places for letters needed at times'), ('BDPLN', NPOOL, 'how many'), ('BDHP', HP0, 'the piece cells that help lends'), ('BDHPN', NHELP, 'how many'),
                   ('BDRIGHT', right, 'column 25'), ('BDCORN', corner, 'the frame without a line'), ('BDORNG', sqtab[0], 'orange')):
    o.write('%s\t= $%02x\t\t; %s\n' % (n, v, note))
o.write('}\n!if BDPART = 1 {\n')
o.write(table('BDSQ', sqtab, 'the nine cells of a square: empty, then each type white and black, each on orange and on white'))
o.write(table('BDLEFT', left, 'column 0'))
o.write(table('BDBOT', bottom, 'row 24, columns 1 to 24'))
o.write(table('BDTITLE', title, 'the title: ' + TITLE.rstrip()))
o.write(table('LMKPAT', THIN, 'the brackets: top left, top right, bottom left, bottom right'))
o.write(table('BDREVC', REV[:14], 'the letters on the bar'))
bits = [sum(1 << b for b in range(8) if 8 * i + b in RES) for i in range(12)]
o.write(table('BDRESB', bits, 'the letters always there: a bit a code'))
o.write('}\n!if BDPART = 2 {\n')
o.write('BDCHSET\t; $F800-$FF3F; noughts where MAIN puts a letter of the ROM, and at the places filled later\n')
for k in range(0, NCH, 2):
    o.write('\t!byte ' + ', '.join('$%02x' % v for c in chset[k:k + 2] for v in (c if isinstance(c, tuple) else (0,) * 8)) + '\n')
o.write('}\n')
o.close()

# ---------------- the count in every state: how many places the letters of each text need
need = lambda s: len({sc(c) for c in s} - set(RES))
end = [s for s in texts('textsd.a') if s[:3] in ('1-0', '0-1', '1/2') or s == 'game end']
stat = ''.join(['Statistics', 'Moves', 'White', 'Black', 'Avg depth', 'Nodes/s', 'Longest', 'F6 move list'])
states = [('status: ' + s, s) for s in texts('textsi.a')] + [('Your move pon', 'Your movepon'), ('Book move pon', 'Book movepon'), ('Check pon', 'Checkpon'), ('Thinking, SPACE moves', 'ThinkingSPACE moves')]
states += [('statistics, ' + s, stat + s) for s in end + ['saved S-', 'no disk', 'disk error']]   # (the last three: a form with the score file)
states += [('insert the CHESS64 disk, ' + s, 'insert theCHESS64 disk' + s) for s in end]
worst = sorted(((need(s), n) for n, s in states), reverse=True)
print('gen_board.py: %d of %d characters, %d always there, %d for help lent; letters at times: at most %d of %d places (%s)' % (used, NCH, always, NHELP, worst[0][0], NPOOL, worst[0][1]))
if worst[0][0] > NPOOL:
    raise SystemExit('gen_board.py: too many letters: %s' % [w for w in worst if w[0] > NPOOL])
