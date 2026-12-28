"""The program's words fit the screen (2026.2's layout: the shown rows 0-16, the panel columns 18-31): the status is two
panel lines split at "|", the first of 13 characters (column 31 is the thinking bar's), the second of 14; the panel's
other lines 14; the key page 17 rows of 32; the title page rows 1-16. Read from the sources as the assembler
sees them, for each of the three programs: the 48K (Xaver IV), the 48K with the network (NET48) and the 128K (MODEL128)."""
import os
import re
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(HERE, '..', 'src')
SRC = ('text.asm', 'textcold.asm', 'textwarm.asm')
PROGRAMS = {'48K': (SRC + ('textkeys.asm',), {}),
            '48K, network': (SRC + ('start48n.asm', 'textholes.asm', 'main.asm'), {'NET48': 1}),
            '128K': (SRC, {'MODEL128': 1})}


def source(name, switches):
    """the lines of a file that the assembler takes, with an INCLUDE's lines in its place. main.asm is read for its own words
    only, without what it includes. A condition on anything but the two switches counts as met."""
    taken = []                              # one entry an open IF: [this branch is taken, a branch was taken]
    with open(os.path.join(DIR, name), encoding='ascii') as f:
        for line in f:
            m = re.match(r'\s+(IF|ELSEIF|ELSE|ENDIF|IFNDEF|IFDEF)\b([^;]*)', line)
            if m:
                word, condition = m.group(1), m.group(2).strip()
                if word in ('IF', 'ELSEIF'):
                    condition = re.sub(r'\b(MODEL128|NET48)\b', lambda k: str(switches.get(k.group(1), 0)), condition)
                    condition = condition.replace('&&', ' and ').replace('||', ' or ').replace('!', ' not ')
                    met = bool(eval(condition)) if re.fullmatch(r'(?:[\s01()]|and|or|not)+', condition) else True
                if word == 'IF':
                    taken.append([met, met])
                elif word in ('IFNDEF', 'IFDEF'):
                    taken.append([True, True])
                elif word == 'ELSEIF':
                    taken[-1] = [met and not taken[-1][1], met or taken[-1][1]]
                elif word == 'ELSE':
                    taken[-1] = [not taken[-1][1], True]
                else:
                    taken.pop()
                continue
            if not all(t[0] for t in taken):
                continue
            m = re.match(r'\s+INCLUDE\s+"([^"]+)"', line)
            if not m:
                yield line
            elif name != 'main.asm':
                yield from source(m.group(1), switches)


def strings(program):
    """label -> list of the strings of its DB lines (a label's block runs to the next label)"""
    out, label = {}, None
    files, switches = PROGRAMS[program]
    for path in files:
        label = path                        # (words before a file's first label)
        out[label] = []
        for line in source(path, switches):
            code, q = '', False             # the line up to its comment (a ';' inside a string is text)
            for c in line:
                if c == '"':
                    q = not q
                elif c == ';' and not q:
                    break
                code += c
            m = re.match(r'^(\w+):', code)
            if m:
                label = m.group(1)
                out[label] = []
            for s in re.findall(r'"([^"]*)"', code):
                out[label].append(s)
            if label and re.search(r'\bDB\s+0\s*$', code.strip()) and not re.findall(r'"', code):
                out[label].append('')       # an empty line of a page
    return out


def key_page(program, s):
    """the key page's lines; on the 48K it goes on in textkeys.asm, a place of its own; with the
    network it has no label in its own file (main.asm KEYPAGE)"""
    return s['textcold.asm'] if program == '48K, network' else s['HELPT'] + s.get('textkeys.asm', [])


STATUS = ['T_THINK', 'T_YOURMV', 'T_WMOVE', 'T_BMOVE', 'T_EDITST', 'T_OVERNO', 'T_ILLEG', 'T_WHAT', 'T_NOBACK',
          'T_NOFWD', 'T_NOHINT', 'T_HINTING', 'T_CLKOFF', 'T_CLKON', 'T_NOPOND', 'T_TAKE', 'T_BADPOS']
ENDS = ['T_E1', 'T_E2', 'T_E3', 'T_E4', 'T_E5', 'T_E6', 'T_E7']
PANEL = ['T_YOUW', 'T_YOUB', 'T_TWOPL', 'T_NAME1', 'T_NAME2', 'T_KEYS1']


def lines2(text):
    a, _, b = text.partition('|')
    return a, b


class TextFits(unittest.TestCase):
    def test_status_lines(self):
        for program in PROGRAMS:
            with self.subTest(program):
                s = strings(program)
                for k in STATUS:
                    a, b = lines2(s[k][0])
                    self.assertLessEqual(len(a), 13, k)
                    self.assertLessEqual(len(b), 14, k)
                # "Thinking d  5|best e2e4"
                self.assertLessEqual(len(s['T_THINK'][0] + s['T_DEPTH'][0]) + 3, 13)
                self.assertLessEqual(len(lines2(s['T_BEST'][0])[1]) + 4, 14)
                for k in ENDS:                      # an ending on line 1, the score and "N: new" on line 2
                    self.assertLessEqual(len(s[k][0]), 13, k)
                for k in ('T_DRAW', 'T_10', 'T_01'):
                    self.assertLessEqual(len(s[k][0]), 14, k)
                self.assertLessEqual(len(lines2(s['T_CHECK'][0])[1]), 14)
                self.assertLessEqual(len(s['T_HINT'][0]) + 4, 13)

    def test_panel(self):
        for program in PROGRAMS:
            with self.subTest(program):
                s = strings(program)
                for k in PANEL:
                    self.assertLessEqual(len(s[k][0]), 14, k)
                self.assertEqual(len(s['T_WHITE'][0]), 7)
                self.assertEqual(len(s['T_BLACK'][0]), 7)
                self.assertLessEqual(len(s['T_LEVEL'][0]) + 5, 14)

    def test_pages(self):
        for program in PROGRAMS:
            with self.subTest(program):
                s = strings(program)
                page = key_page(program, s)
                for line in page + s['TITLET']:
                    self.assertLessEqual(len(line), 32, repr(line))
                self.assertEqual(len(page), 16 if program == '48K, network' else 17, 'the key page has 17 shown rows')
                self.assertLessEqual(1 + len(s['TITLET']), 17, 'the title page: rows 1-16')

    def test_every_key_on_the_key_page(self):
        for program in PROGRAMS:
            page = ' '.join(key_page(program, strings(program)))
            for key in ('N new', 'B a move back', 'R a move', 'S swap', 'T time', 'E set up', 'H hint', 'M two',
                        'C clocks', 'F flip', 'I or ?', 'SPACE', 'CAPS 5-8', '0 deletes', 'e7e8'):
                self.assertIn(key, page, f'{program}: {key}')
            if program != '48K, network':   # there the key itself says that it does not ponder
                self.assertIn('P pondering', page, program)

    def test_128k(self):
        """the 128K tape's own lines: the refusal on a machine without paging (rows 7-9, 32 columns), and the strip's fixed
        words: "depth 40  nodes 99999  99.9 s" must leave the 30 columns of row 20 (STRIP cuts there anyway) room for its
        numbers"""
        s = strings('128K')
        for k in ('T_NO128A', 'T_NO128B', 'T_NO128C'):
            self.assertLessEqual(len(s[k][0]), 32, k)
        fixed = len(s['T_SDEPTH'][0]) + len(s['T_SNODES'][0]) + 2 + 1 + len(s['T_SSEC'][0])
        self.assertLessEqual(fixed + 2 + 5 + 3, 30)
        for k in ('T_SBOOK', 'T_SONLY'):
            self.assertLessEqual(len(s[k][0]), 30, k)

    def test_engine_line(self):
        """the title page's third row: "Engine: Xaver V" and the network's name behind it"""
        s = strings('48K, network')
        self.assertEqual(s['T_NET'], [' NNUE 16'])
        self.assertLessEqual(len(s['T_ENGINE'][0] + 'Xaver V' + s['T_NET'][0]), 32)


if __name__ == '__main__':
    unittest.main()
