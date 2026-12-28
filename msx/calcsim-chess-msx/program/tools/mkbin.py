#!/usr/bin/env python3
"""mkbin: CHESS.BIN, the one-file edition of CalcSim Chess MSX (release 2026.2) for BLOAD"CHESS.BIN",R.

The file is the program's BLOAD image (header FEh, start, end, run; then 8000h up to its end), which is all that
BLOAD reads, followed by the six data files packed in a fixed order: CHESSSTR.BIN, CHESSSTK.BIN, CHESSENG.BIN,
KPKA.BIN, KPKD.BIN, BOOK.BIN. The program's file shim (program/src/fshim.asm, assembled with -DBINARC) opens CHESS.BIN
again and reads each member at its offset. Those offsets are fixed by the program as symbols (A_STR ... A_BOOK,
A_END in program/src/main.asm); this tool packs the members, checks every offset and the total against them, and
writes the file.

usage: mkbin.py OUT.BIN UI.sym CHESSMSX.BIN CHESSSTR.BIN CHESSSTK.BIN CHESSENG.BIN KPKA.BIN KPKD.BIN BOOK.BIN [TABLES.BIN [NETENG.BIN NETA.BIN NETB.BIN NETR.BIN]]
"""
import sys

from mkrom import symbols


def build(out, sym, prog, members):
    s = symbols(sym)
    data = bytearray(open(prog, 'rb').read())
    assert data[0] == 0xFE, 'CHESSMSX.BIN is not a BLOAD image'
    end = int.from_bytes(data[3:5], 'little')
    assert len(data) == 7 + end + 1 - s['PSTART'], 'CHESSMSX.BIN holds more or less than its BLOAD range'
    keys = ['STR', 'STK', 'ENG', 'KPKA', 'KPKD', 'BOOK'] + (['TAB'] if 'A_TAB' in s else [])   # (Xaver IV: TABLES.BIN)
    keys += ['NENG', 'NETA', 'NETB', 'NETR'] if 'A_NENG' in s else []
    assert len(members) == len(keys), f'{len(members)} files, the program reads {len(keys)}'
    for key, path in zip(keys, members):
        assert len(data) == s['A_' + key], f'{key} would start at {len(data)}, the program reads it at {s["A_" + key]}'
        blob = open(path, 'rb').read()
        data += blob
        print(f'  {s["A_" + key]:6d}  {key:4s} {len(blob):6d} bytes')
    assert len(data) == s['A_END'], f'CHESS.BIN is {len(data)} bytes, the program expects {s["A_END"]}'
    open(out, 'wb').write(data)


if __name__ == '__main__':
    if len(sys.argv) not in (10, 11, 15):
        sys.exit(__doc__)
    build(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:])
