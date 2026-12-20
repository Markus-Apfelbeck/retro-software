"""The engine's avoid list (FAVD, engine/src/avoid.asm): engine/src/avtab.asm is generated from engine/data/avoid.txt
by engine/tools/avoidgen.py and must stay in step with it, and the generator's key is the engine's.

The keys were checked against the engine itself when the list was made (19 Dec 2026): a build whose list named, for
each of the 28 positions, the move the engine plays there changed all 28 moves in the project's cycle-counting
harness. The two key values below are those of that check (the start position after 1.e4 d5, and the first entry
with Black to move), so a change of the generator that alters keys fails here.
Run: python3 -m unittest discover -s xaver/tests (xaver/build.sh runs it)"""

import os
import subprocess
import sys
import tempfile
import unittest

ENGINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'engine')
sys.path.insert(0, os.path.join(ENGINE, 'tools'))
import avoidgen as AG  # noqa: E402


def zk(fen4):
    board, stm, cas, _ep = fen4.split()
    zob, zce = AG.tables()
    castl = 0 if cas == '-' else sum(AG.CASTLE[c] for c in cas)
    return AG.key(AG.parse_board(board), castl, stm == 'b', zob, zce)


class AvoidList(unittest.TestCase):
    def test_table_is_generated_from_the_data(self):
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, 'avtab.asm')
            subprocess.run([sys.executable, os.path.join(ENGINE, 'tools', 'avoidgen.py'),
                            os.path.join(ENGINE, 'data', 'avoid.txt'), out], check=True, capture_output=True)
            with open(out) as a, open(os.path.join(ENGINE, 'src', 'avtab.asm')) as b:
                self.assertEqual(a.read(), b.read(), 'avtab.asm is stale: run tools/avoidgen.py')

    def test_keys_are_the_engines(self):
        self.assertEqual(zk('rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq -'), 0x1C1777E5)
        self.assertEqual(zk('r1bqkb1r/ppp1pppp/3p1n2/3Pn3/4PP2/2N5/PPP3PP/R1BQKBNR b KQkq -'), 0x0E6D63DB)

    def test_bad_lines_are_refused(self):
        with tempfile.TemporaryDirectory() as d:
            src = os.path.join(d, 'avoid.txt')
            for line in ('8/8/8/8/8/8/K6k w - - ; a1a2',                # one rank short
                         '8/8/8/8/8/8/8/K6k w - - ; b1b2',              # no piece on b1
                         '8/8/8/8/8/8/8/K6k b - - ; a1a2'):             # not the side to move's piece
                with open(src, 'w') as f:
                    f.write(line + '\n')
                with self.assertRaises(SystemExit):
                    AG.entries(src)


if __name__ == '__main__':
    unittest.main()
