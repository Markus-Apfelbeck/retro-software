"""The built language tables (CHESSSTR.BIN, CHESSSTK.BIN): every pointer leads to its own text and that text's 0.

Texts that are the end of another text share its bytes (strings.py, shared_tails), so a wrong offset would show another
text's end. Needs a build (sh build.sh)."""
import os
import sys
import unittest

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'program')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import strings as S     # noqa: E402

BASE = 0xD400           # STRVRAM, defs.asm: the address the tables are assembled for


class StringTables(unittest.TestCase):
    def check(self, name, kana):
        path = os.path.join(ROOT, 'build', name)
        if not os.path.exists(path):
            self.skipTest('no build')
        with open(path, 'rb') as f:
            data = f.read()
        word = lambda at: data[at - BASE] | data[at - BASE + 1] << 8
        for li, lang in enumerate(S.LANGS):
            table = word(BASE + 2 * li)
            for i, s in enumerate(S.STRINGS):
                want = bytes(S.encode(S.kana_text(s) if kana and lang == 'JA' else s[1 + li])) + b'\0'
                at = word(table + 2 * i) - BASE
                self.assertEqual(data[at:at + len(want)], want, f'{lang} {s[0]}')

    def test_full(self):
        self.check('CHESSSTR.BIN', False)

    def test_kana(self):
        self.check('CHESSSTK.BIN', True)


if __name__ == '__main__':
    unittest.main()
