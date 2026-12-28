#!/usr/bin/env python3
"""mkrom: the ROM cartridge image of CalcSim Chess MSX (release 2026.2), a 128 KB ASCII8 MegaROM.

The layout is not decided here. The cartridge build of the program (program/src/cart.asm, assembled with -DCART) fixes
the bank of every part as symbols (B_PROG, B_STR ... B_BOOK) and its lengths (L_PROG, L_STR, L_STK, L_ENG, and
the engine's KPKLENA, KPKLEND, BOOKLEN); its bank 0 holds the directory built from the same symbols. This tool
reads them from the build's symbol file, puts each part at the start of its bank and refuses any part whose
length differs from what the program will read. Unused bytes are FFh, as in an erased EPROM.

usage: mkrom.py OUT.rom UI.sym BANK0.BIN CHESSMSX.BIN CHESSSTR.BIN CHESSSTK.BIN CHESSENG.BIN KPKA.BIN KPKD.BIN BOOK.BIN [TABLES.BIN [NETENG.BIN NETA.BIN NETB.BIN NETR.BIN]]
"""
import sys

BANK = 0x2000


def symbols(path):
    """The EQU and label values of an sjasmplus symbol file (lines "NAME: EQU 0x0000ABCD")."""
    out = {}
    for line in open(path):
        name, _, rest = line.partition(': EQU ')
        if rest:
            out[name.strip()] = int(rest.strip(), 16)
    return out


def build(out, sym, bank0, prog, parts):
    s = symbols(sym)
    nbanks = s['CNBANKS']
    img = bytearray(b'\xff' * (nbanks * BANK))
    b0 = open(bank0, 'rb').read()
    assert len(b0) == BANK and b0[:2] == b'AB', 'bank 0 is not the cartridge header'
    img[:BANK] = b0
    data = open(prog, 'rb').read()
    assert data[0] == 0xFE, 'CHESSMSX.BIN is not a BLOAD image'
    start, end = int.from_bytes(data[1:3], 'little'), int.from_bytes(data[3:5], 'little')
    assert (start, end + 1) == (s['PSTART'], s['PEND']), 'CHESSMSX.BIN is not this build\'s program'
    entries = [('PROG', data[7:], s['L_PROG'])]
    lens = {'STR': s['L_STR'], 'STK': s['L_STK'], 'ENG': s['L_ENG'],
            'KPKA': s['KPKLENA'], 'KPKD': s['KPKLEND'], 'BOOK': s['BOOKLEN']}
    keys = ['STR', 'STK', 'ENG', 'KPKA', 'KPKD', 'BOOK']
    if 'B_TAB' in s:                            # a program for Xaver IV reads TABLES.BIN too
        keys.append('TAB')
        lens['TAB'] = s['TABLEN']
    if 'B_NENG' in s:                           # and one for the network its engine and files
        for k in ('NENG', 'NETA', 'NETB', 'NETR'):
            keys.append(k)
            lens[k] = s[k + 'LEN']
    assert len(parts) == len(keys), f'{len(parts)} files, the program reads {len(keys)}'
    for key, path in zip(keys, parts):
        entries.append((key, open(path, 'rb').read(), lens[key]))
    for key, blob, want in entries:
        assert len(blob) == want, f'{key}: {len(blob)} bytes, the program reads {want}'
        at = s['B_' + key] * BANK
        assert at + len(blob) <= len(img), f'{key} passes the end of the cartridge'
        img[at:at + len(blob)] = blob
        print(f'  bank {s["B_" + key]:2d}  {key:4s} {len(blob):6d} bytes')
    open(out, 'wb').write(img)


if __name__ == '__main__':
    if len(sys.argv) not in (11, 12, 16):
        sys.exit(__doc__)
    build(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5:])
