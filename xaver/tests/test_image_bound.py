"""FRTB's bank image (engine/tools/rtimage.py) is written only if FVD8's step bound (engine/tools/stepbound.py) is proved
for it. The case that made this a rule (21 December 2026): a root-fill term that the bound did not know reached a screen
unchecked, and 17.5 % of a sample of roots then held a move whose step left -128..127. Three cases are planted here:
the released data must pass; a term the bound does not know must be refused; a known term with a weight that breaks
the bound must be refused. A refused image leaves no file behind.

The tests use build/zx128iv.sym, which xaver/build.sh makes before it runs them (skipped without it), and sjasmplus.
Run: python3 -m unittest discover -s xaver/tests (xaver/build.sh runs it)"""

import os
import re
import subprocess
import sys
import tempfile
import unittest

ENGINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'engine')
SYM = os.path.join(ENGINE, 'build', 'zx128iv.sym')
DATA = os.path.join(ENGINE, 'data', 'rtlean2.txt')


def rtimage(data, out):
    return subprocess.run([sys.executable, '-B', os.path.join(ENGINE, 'tools', 'rtimage.py'), os.path.join(ENGINE, 'src'),
                           SYM, data, out], capture_output=True, text=True)


@unittest.skipUnless(os.path.exists(SYM), 'build/zx128iv.sym missing: run xaver/build.sh')
class ImageBound(unittest.TestCase):
    def planted(self, d, edit):
        path = os.path.join(d, 'planted.txt')
        with open(DATA) as f, open(path, 'w') as g:
            g.write(edit(f.read()))
        return path

    def test_released_data_passes(self):
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, 'x.img')
            r = rtimage(DATA, out)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertTrue(os.path.exists(out))

    def test_unknown_term_is_refused(self):
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, 'x.img')
            r = rtimage(self.planted(d, lambda s: s + '\nterm MOB 6 6\n'), out)
            self.assertNotEqual(r.returncode, 0)
            self.assertIn('MOB', r.stdout + r.stderr)                # the refusal names the term
            self.assertFalse(os.path.exists(out) or os.path.exists(out + '.unproved'))

    def test_broken_bound_is_refused(self):
        with tempfile.TemporaryDirectory() as d:
            out = os.path.join(d, 'x.img')
            data = self.planted(d, lambda s: re.sub(r'^term ROOK_OPEN .*$', 'term ROOK_OPEN 120 18', s, flags=re.M))
            r = rtimage(data, out)
            self.assertNotEqual(r.returncode, 0)
            self.assertIn('TOO LARGE', r.stdout + r.stderr)
            self.assertFalse(os.path.exists(out) or os.path.exists(out + '.unproved'))


if __name__ == '__main__':
    unittest.main()
