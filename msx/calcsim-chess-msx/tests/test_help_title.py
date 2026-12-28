"""The help page's title row of CalcSim Chess MSX: the heading S_H0 and the program's name line NAMEF stay apart
(2026.4 revision 2, calcsim #4440).

The heading starts at pixel 16, the name line ends at pixel 512 - 16 (panel.asm HELP). 2026.4 lengthened the name from
"... 2026.3 Xaver 1" to "... 2026.4 Xaver II", and on the released 2026.4 media the German heading "Tasten und Maus" ran
under the name; the English one touched it. The build now refuses a heading that leaves less than one Latin space
(program/tools/strings.py check_help_title), and these tests hold that check to the measured 2026.4 row. 2026.5
lengthened the name by one more character ("... 2026.5 Xaver III") and 2026.6 by two ("... 2026.6 Xaver III.1",
as wide in 2026.7);
the headings of revision 2 still leave a space.
Run: python3 -m unittest discover -s msx/calcsim-chess-msx/tests"""

import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'program', 'tools'))
import strings as ST      # noqa: E402
import strings_kana as SK  # noqa: E402

NAME = 'CalcSim Chess MSX – 2026.7 Xaver III.1'
NAME_IV = 'CalcSim Chess MSX – 2026.8 Xaver IV'                    # 2026.8, the engine Xaver IV
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'RELEASE'), encoding='ascii') as f:
    NAME_NET = 'MSX – ' + ' '.join(f.read().split('\n')[:2])          # with the network: the page's line begins at "MSX" (panel.asm NAMEH)
NAME_24 = 'CalcSim Chess MSX – 2026.4 Xaver II'                       # the name line of 2026.4 and its revision 2
OLD_H0 = ('Keys and mouse', 'Tasten und Maus', 'キーとマウス', 'ｷｰﾄ ﾏｳｽ')   # the headings of 2026.4 (revision 1)


class HelpTitle(unittest.TestCase):
    def test_name_line_is_read_from_the_source(self):
        self.assertEqual(ST.namef(iv=False, net=False), NAME)
        self.assertEqual(ST.namef(iv=True, net=False), NAME_IV)
        self.assertEqual(ST.namef(net=True), NAME_NET)
        self.assertEqual(ST.check_help_title(NAME_NET), [])
        self.assertEqual(ST.drawn_px(NAME), 358)              # drawn 358 wide, 138..496 (2026.5: 344, 152..496)
        self.assertEqual(ST.drawn_px(NAME_24), 333)           # 2026.4: drawn 334 wide (rounded up to even), 162..496

    def test_every_heading_leaves_a_space(self):
        self.assertEqual(ST.check_help_title(), [])

    def test_a_help_line_too_long_is_found(self):
        saved = ST.STRINGS
        try:
            ST.STRINGS = [s if s[0] != 'S_H1' else (s[0], s[1], s[2] + ' x', s[3], s[4]) for s in saved]
            bad = ST.check_help_title(NAME)
            self.assertEqual(len(bad), 1)
            self.assertTrue(bad[0].startswith('S_H1 DE'))
        finally:
            ST.STRINGS = saved

    def test_the_2026_4_name_line_also_fits(self):
        self.assertEqual(ST.check_help_title(NAME_24), [])

    def test_the_released_2026_4_row_is_found(self):
        saved, kana = ST.STRINGS, SK.KANA.get('S_H0')
        try:
            ST.STRINGS = [s if s[0] != 'S_H0' else (s[0],) + OLD_H0[:3] + (s[4],) for s in saved]
            SK.KANA['S_H0'] = OLD_H0[3]
            bad = ST.check_help_title(NAME_24)
            self.assertEqual([b.split()[1] for b in bad], ['EN', 'DE', 'JA'])
            self.assertIn("'Tasten und Maus': -5 px", bad[1])    # under the name: the overlap seen on the screen
        finally:
            ST.STRINGS, SK.KANA['S_H0'] = saved, kana


if __name__ == '__main__':
    unittest.main()
