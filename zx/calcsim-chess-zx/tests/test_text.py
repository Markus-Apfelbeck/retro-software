"""The program's words fit the screen: 32 columns a row; the status line 31 (column 31 is the thinking indicator);
the panel 14 (columns 18-31). Read from src/text.asm as the assembler sees the strings."""
import os
import re
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src', 'text.asm')


def strings():
    """label -> list of the strings of its DB lines (a label's block runs to the next label)"""
    out, label = {}, None
    for line in open(SRC, encoding='ascii'):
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
    return out


STATUS = ['T_THINK', 'T_YOURMV', 'T_WMOVE', 'T_BMOVE', 'T_EDITST', 'T_OVERNO', 'T_ILLEG', 'T_WHAT', 'T_NOBACK',
          'T_NOFWD', 'T_NOHINT', 'T_HINTING', 'T_CLKOFF', 'T_CLKON', 'T_NOPOND', 'T_TAKE', 'T_BADPOS']
ENDS = ['T_E1', 'T_E2', 'T_E3', 'T_E4', 'T_E5', 'T_E6', 'T_E7']
PANEL = ['T_YOUW', 'T_YOUB', 'T_TWOPL']


class TextFits(unittest.TestCase):
    def test_status_lines(self):
        s = strings()
        for k in STATUS:
            self.assertLessEqual(len(s[k][0]), 31, k)
        # "Thinking  depth NNN  e2e4"
        self.assertLessEqual(len(s['T_THINK'][0] + s['T_DEPTH'][0]) + 3 + 2 + 4, 31)
        # an ending, its score and ", check" never meet; the longest ending with " 1/2-1/2"
        for k in ENDS:
            self.assertLessEqual(len(s[k][0]) + len(s['T_DRAW'][0]), 31, k)
        self.assertLessEqual(len(s['T_YOURMV'][0] + s['T_CHECK'][0]), 31)
        self.assertLessEqual(len(s['T_HINT'][0]) + 4, 31)

    def test_panel(self):
        s = strings()
        for k in PANEL:
            self.assertLessEqual(len(s[k][0]), 14, k)
        self.assertEqual(len(s['T_WHITE'][0]), 7)
        self.assertEqual(len(s['T_BLACK'][0]), 7)
        self.assertLessEqual(len(s['T_LEVEL'][0]) + 5, 14)

    def test_pages(self):
        s = strings()
        for k in ('HELPT', 'TITLET', 'T_KEYS1', 'T_KEYS2', 'T_NAME'):
            for line in s[k]:
                self.assertLessEqual(len(line), 32, f'{k}: {line!r}')
        self.assertLessEqual(len(s['HELPT']), 24, 'the key page has 24 rows')
        self.assertLessEqual(4 + 2 * (len(s['TITLET']) - 1), 23, 'the title page')


if __name__ == '__main__':
    unittest.main()
