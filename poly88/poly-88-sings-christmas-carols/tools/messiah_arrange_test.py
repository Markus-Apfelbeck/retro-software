#!/usr/bin/env python3
"""Tests of tools/messiah-arrange.py's LilyPond reader (#2076: a plain whole-bar rest R1 took no time).
usage: python3 -I tools/messiah_arrange_test.py   (src/messiah-tools.test.ts runs it under vitest)"""
import importlib.util
import os
import unittest

_here = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("messiah_arrange", os.path.join(_here, "messiah-arrange.py"))
arrange = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(arrange)


class WholeBarRests(unittest.TestCase):
    def test_plain_r1_is_one_bar(self):
        # a quarter, a whole bar's rest, a quarter: the second note starts a bar (16 sixteenths) after the first ends
        self.assertEqual(arrange.parse_text("do4 R1 mi4"), [(0, 4, 48), (20, 4, 52)])

    def test_r1_with_count(self):
        self.assertEqual(arrange.parse_text("R1*3 sol4"), [(48, 4, 55)])

    def test_plain_and_counted_together(self):
        self.assertEqual(arrange.parse_text("R1 R1*2 la'8"), [(48, 2, 69)])

    def test_lower_case_rest_and_dots(self):
        self.assertEqual(arrange.parse_text("r4. si,8 do'2"), [(6, 2, 47), (8, 8, 60)])


if __name__ == "__main__":
    unittest.main()
