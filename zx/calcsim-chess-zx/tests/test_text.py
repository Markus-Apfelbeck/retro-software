"""The program's words fit the screen (2026.2's layout: the shown rows 0-16, the panel columns 18-31): the status is two
panel lines split at "|", the first of 13 characters (column 31 is the thinking bar's), the second of 14; the panel's
other lines 14; the key page 17 rows of 32; the title page rows 1-16. Read from src/text.asm and src/textcold.asm as
the assembler sees the strings."""
import os
import re
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = [os.path.join(HERE, '..', 'src', f) for f in ('text.asm', 'textcold.asm', 'textwarm.asm')]


def source(path):
    """the file's lines, with an INCLUDE's lines in its place (textcold.asm's key page goes on in textkeys.asm)"""
    with open(path, encoding='ascii') as f:
        for line in f:
            m = re.match(r'\s+INCLUDE\s+"([^"]+)"', line)
            if m:
                yield from source(os.path.join(os.path.dirname(path), m.group(1)))
            else:
                yield line


def strings():
    """label -> list of the strings of its DB lines (a label's block runs to the next label)"""
    out, label = {}, None
    for path in SRC:
        for line in source(path):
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


STATUS = ['T_THINK', 'T_YOURMV', 'T_WMOVE', 'T_BMOVE', 'T_EDITST', 'T_OVERNO', 'T_ILLEG', 'T_WHAT', 'T_NOBACK',
          'T_NOFWD', 'T_NOHINT', 'T_HINTING', 'T_CLKOFF', 'T_CLKON', 'T_NOPOND', 'T_TAKE', 'T_BADPOS']
ENDS = ['T_E1', 'T_E2', 'T_E3', 'T_E4', 'T_E5', 'T_E6', 'T_E7']
PANEL = ['T_YOUW', 'T_YOUB', 'T_TWOPL', 'T_NAME1', 'T_NAME2', 'T_KEYS1']


def lines2(text):
    a, _, b = text.partition('|')
    return a, b


class TextFits(unittest.TestCase):
    def test_status_lines(self):
        s = strings()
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
        s = strings()
        for k in PANEL:
            self.assertLessEqual(len(s[k][0]), 14, k)
        self.assertEqual(len(s['T_WHITE'][0]), 7)
        self.assertEqual(len(s['T_BLACK'][0]), 7)
        self.assertLessEqual(len(s['T_LEVEL'][0]) + 5, 14)

    def test_pages(self):
        s = strings()
        for k in ('HELPT', 'TITLET'):
            for line in s[k]:
                self.assertLessEqual(len(line), 32, f'{k}: {line!r}')
        self.assertEqual(len(s['HELPT']), 17, 'the key page has the 17 shown rows')
        self.assertLessEqual(1 + len(s['TITLET']), 17, 'the title page: rows 1-16')

    def test_every_key_on_the_key_page(self):
        page = ' '.join(strings()['HELPT'])
        for key in ('N new', 'B a move back', 'R a move', 'S swap', 'T time', 'E set up', 'H hint', 'M two',
                    'C clocks', 'F flip', 'P pondering', 'I or ?', 'SPACE', 'CAPS 5-8', '0 deletes', 'e7e8'):
            self.assertIn(key, page, key)

    def test_128k(self):
        """the 128K tape's own lines: the refusal on a machine without paging (rows 7-9, 32 columns), both title lines
        (main.asm assembles one of the two TITLET blocks), and the strip's fixed words: "depth 40  nodes 99999  99.9 s"
        must leave the 30 columns of row 20 (STRIP cuts there anyway) room for its numbers"""
        s = strings()
        for k in ('T_NO128A', 'T_NO128B', 'T_NO128C'):
            self.assertLessEqual(len(s[k][0]), 32, k)
        titles = [re.findall(r'"([^"]*)"', l)[0] for path in SRC for l in open(path, encoding='ascii')
                  if l.startswith('TITLET:')]
        self.assertEqual(len(titles), 2)
        for t in titles:
            self.assertLessEqual(len(t), 32, t)
        fixed = len(s['T_SDEPTH'][0]) + len(s['T_SNODES'][0]) + 2 + 1 + len(s['T_SSEC'][0])
        self.assertLessEqual(fixed + 2 + 5 + 3, 30)
        for k in ('T_SBOOK', 'T_SONLY'):
            self.assertLessEqual(len(s[k][0]), 30, k)


if __name__ == '__main__':
    unittest.main()
