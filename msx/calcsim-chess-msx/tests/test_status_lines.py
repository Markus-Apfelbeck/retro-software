"""The status lines of CalcSim Chess MSX fit their box, measured on the program's own font (2026.3 revision 5).

The status box is L_PW pixels wide; its text starts 4 pixels in and must end 4 pixels before the right edge. Up to
revision 4 seven status lines were wider and the box cut them off; the build now refuses such a line
(program/tools/strings.py check_status), and these tests hold that check to the measured lines of revision 4.
Run: python3 -m unittest discover -s msx/calcsim-chess-msx/tests"""

import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'program', 'tools'))
import layout             # noqa: E402
import strings as ST      # noqa: E402

ROOM = layout.PW - 4 - 4

# revision 4's lines that ran into the box's edge, with their widths in SCREEN 7 pixels (18 Dec 2026)
R4_OVERFLOWS = [
    ('Kein erlaubter Zug', 170),
    ('Tipp: RETURN spielt ihn', 199),
    ('Ergebnis gesichert', 166),
    ('Hint: RETURN plays it', 183),
    ('ヒント:RETURNで指す', 213),
    ('ステイルメイト', 168),
    ('ディスクエラー', 168),
]


class StatusLines(unittest.TestCase):
    def test_the_box(self):
        self.assertEqual(layout.PW, 164)
        self.assertEqual(ROOM, 156)

    def test_every_status_line_fits(self):
        self.assertEqual(ST.check_status(), [])

    def test_revision_4_lines_are_measured_too_wide(self):
        for text, width in R4_OVERFLOWS:
            with self.subTest(text=text):
                self.assertEqual(ST.drawn_px(text), width)
                self.assertGreater(width, ROOM)

    def test_a_check_finds_a_line_too_wide(self):
        saved = ST.STRINGS
        try:
            ST.STRINGS = [s if s[0] != 'S_ILLEGAL' else (s[0], s[1], 'Kein erlaubter Zug', s[3], s[4])
                          for s in saved]
            self.assertEqual(len(ST.check_status()), 1)
        finally:
            ST.STRINGS = saved

    def test_full_width_and_half_width_measures(self):
        self.assertEqual(ST.drawn_px('指す'), 48)                     # 24 pixels a Kanji ROM character
        self.assertEqual(ST.drawn_px('ｽﾃｲﾙﾒｲﾄ'), 77)                   # the program's own half-width kana


if __name__ == '__main__':
    unittest.main()
