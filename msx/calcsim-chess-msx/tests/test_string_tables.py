"""The built language tables (CHESSSTR.BIN, CHESSSTK.BIN): every pointer leads to its own text and that text's 0.

Texts that are the end of another text share its bytes (strings.py, shared_tails), so a wrong offset would show another
text's end. Xaver IV's help line (strings.py, apart) stands behind the data files' loader, in the program file: its pointers
lead to the VRAM address AVPUT copies it to. Needs a build (sh build.sh)."""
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
        away, up = self.apart()
        word = lambda at: data[at - BASE] | data[at - BASE + 1] << 8
        for li, lang in enumerate(S.LANGS):
            table = word(BASE + 2 * li)
            for i, s in enumerate(S.STRINGS):
                want = bytes(S.encode(S.kana_text(s) if kana and lang == 'JA' else s[1 + li])) + b'\0'
                at = word(table + 2 * i)
                d, at = (away, at - up) if S.apart(s) else (data, at - BASE)
                self.assertGreaterEqual(at, 0, f'{lang} {s[0]}')
                self.assertEqual(d[at:at + len(want)], want, f'{lang} {s[0]}')

    def apart(self):
        """the bytes AVPUT copies to VRAM (avg.asm's code, the loader, the texts) and their address there"""
        if not any(map(S.apart, S.STRINGS)):
            return b'', 0
        with open(os.path.join(ROOT, 'build', 'ui.sym')) as f:
            sym = {l.split(':')[0]: int(l.split('0x')[1], 16) for l in f if ': EQU 0x' in l}
        with open(os.path.join(ROOT, 'build', 'CHESSMSX.BIN'), 'rb') as f:
            prog = f.read()[7:]             # behind the BLOAD header
        at = sym['AVSRC'] - sym['PSTART']
        return prog[at:at + sym['AVLEN'] + sym['DLLEN'] + sym['XTLEN']], sym['AVVRAM']

    def test_full(self):
        self.check('CHESSSTR.BIN', False)

    def test_kana(self):
        self.check('CHESSSTK.BIN', True)


if __name__ == '__main__':
    unittest.main()
