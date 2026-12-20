"""The disk ROM's two exits F323h and F325h, read from the built program as the kernel reads them.

Both hold the address of a cell, and the cell holds the routine's address. Up to 2026.7 F325h held the routine's own
address (calcsim #4657): the kernel of MSX-DOS 2 then jumped to the address made of the routine's first two bytes.
The test reads build.sh's output, so it runs after a build; without one it is skipped.
Run: python3 -m unittest discover -s msx/calcsim-chess-msx/tests"""

import os
import unittest

BUILD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'program', 'build')
ORG = 0x8000                        # the program's load address, behind a 7-byte BSAVE header
EXITS = {0xF323: 'DSKERR', 0xF325: 'DSKABT'}


def symbols(path):
    with open(path) as f:
        return {n: int(v, 16) for n, v in (line.split(': EQU ') for line in f if ': EQU 0x' in line)}


def reached(code, at, exit_cell):
    """The address the kernel reaches through exit_cell: the first LD HL,nn / LD (exit_cell),HL from `at` on."""
    store = bytes([0x22, exit_cell & 255, exit_cell >> 8])
    i = code.index(store, at - ORG)
    if code[i - 3] != 0x21:
        raise AssertionError('no LD HL,nn in front of the store')
    cell = code[i - 2] | code[i - 1] << 8
    return code[cell - ORG] | code[cell - ORG + 1] << 8


class DiskExits(unittest.TestCase):
    def test_both_exits_reach_their_routine(self):
        seen = 0
        for edition in ('', 'cart', 'bin'):
            sym, binary = (os.path.join(BUILD, edition, n) for n in ('ui.sym', 'CHESSMSX.BIN'))
            if not (os.path.exists(sym) and os.path.exists(binary)):
                continue
            s = symbols(sym)
            if 'DKAP' not in s:     # built with DKABCL=0: 2026.7, byte for byte
                continue
            with open(binary, 'rb') as f:
                code = f.read()[7:]
            seen += 1
            for exit_cell, routine in EXITS.items():
                with self.subTest(edition=edition or 'disk', exit=hex(exit_cell)):
                    self.assertEqual(reached(code, s['DSKCALL'], exit_cell), s[routine])
        if not seen:
            self.skipTest('no build with DKABCL=1')


if __name__ == '__main__':
    unittest.main()
