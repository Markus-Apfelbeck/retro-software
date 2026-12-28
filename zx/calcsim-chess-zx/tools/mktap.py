#!/usr/bin/env python3
"""mktap.py - the tape of CalcSim Chess ZX Spectrum: a BASIC loader and two code blocks, as a .tap file.

The loader (autostart line 10) is one line:
    10 CLEAR 24575: LOAD ""CODE: LOAD ""CODE: RANDOMIZE USR 24576
CLEAR puts the BASIC system's stack below 6000h, where the program loads (its first block); the second block is the
engine at 8100h (its file from xaver/engine, MACH 1). RANDOMIZE USR starts the program at 6000h, which takes the
machine over (IM 2, its own stack) and never returns to BASIC.

The .tap format: every block is its length (2 bytes, little endian), a flag byte (00h header, FFh data), the bytes and
an XOR checksum over flag and bytes; a header is the type (0 program, 3 code), a 10-character name, the length and
two parameters (program: the autostart line and the program's length; code: the load address and 32768) [1].

The 128K tape (build.sh's second tape) has the same four blocks: the program at 6000h (to the engine's cells at
7AF0h), the engine (MACH 2) at 8100h and the cold text at FB00h, in RAM bank 0, which BASIC has at C000h while it
loads; the options --name (the loader's name) and --uilimit (the program's end) say so. --start is where the program begins when it is not
its block's first byte (the 48K tape with a network, whose block has weights in front). --image FILE adds a last block
at C000h, clear of the cold text, for a program that moves it to a bank of its own (2026.3 to 2026.5). --banks LIST adds the blocks which the program loads
itself after its start (2026.6, main.asm NETLD): BANK:FILE[:OFFSET:LENGTH], separated by commas, without headers, each with its bank as flag byte.

usage: mktap.py [--name NAME] [--uilimit ADDR] [--start ADDR] [--image FILE] [--banks LIST] OUT.tap UI.BIN UI_ADDR ENGINE.BIN ENGINE_ADDR [COLD.BIN COLD_ADDR]

[1] Sinclair Research, ZX Spectrum BASIC Programming (Vickers, 1982), chapter 20 "Storage of data"; the .tap container
    as documented in the World of Spectrum format notes (a byte copy of the ROM's tape blocks with lengths).
"""
import sys

T_CLEAR, T_LOAD, T_CODE, T_RANDOMIZE, T_USR = 0xFD, 0xEF, 0xAF, 0xF9, 0xC0


def number(n):
    """a BASIC number in a line: its digits, then 0Eh and the 5-byte small-integer form"""
    return str(n).encode() + bytes([0x0E, 0, 0, n & 0xFF, n >> 8, 0])


def basic_line(num, body):
    body = body + b'\x0d'
    return bytes([num >> 8, num & 0xFF, len(body) & 0xFF, len(body) >> 8]) + body


def block(flag, data):
    x = flag
    for b in data:
        x ^= b
    blk = bytes([flag]) + data + bytes([x])
    return bytes([len(blk) & 0xFF, len(blk) >> 8]) + blk


def header(typ, name, length, p1, p2):
    n = name.encode().ljust(10)[:10]
    return block(0x00, bytes([typ]) + n + bytes([length & 0xFF, length >> 8, p1 & 0xFF, p1 >> 8, p2 & 0xFF, p2 >> 8]))


def main(out, ui, ui_addr, eng, eng_addr, cold=None, cold_addr=None, name='CalcSim ZX', uilimit=0x7F00, image=None, banks=None, start=None):
    ui_addr, eng_addr = int(ui_addr, 0), int(eng_addr, 0)
    start = ui_addr if start is None else start
    n = (3 if cold else 2) + bool(image)          # code blocks: the program, the engine, and (2026.2) the cold text
    load = b''.join(b':' + bytes([T_LOAD]) + b'""' + bytes([T_CODE]) for _ in range(n))
    prog = basic_line(10, bytes([T_CLEAR]) + number(ui_addr - 1) + load + b':' + bytes([T_RANDOMIZE, T_USR])
                      + number(start))
    u, e = open(ui, 'rb').read(), open(eng, 'rb').read()
    assert ui_addr + len(u) <= uilimit and eng_addr + len(e) <= (0xC000 if eng_addr < 0xC000 else 0xFF58)     # (BASIC's stack is below the program)
    tap = (header(0, name, len(prog), 10, len(prog)) + block(0xFF, prog)
           + header(3, 'CHESSZX', len(u), ui_addr, 32768) + block(0xFF, u)
           + header(3, 'XAVER', len(e), eng_addr, 32768) + block(0xFF, e))
    if cold:                                      # after the engine: in the engine file's free bytes (48K), or in
        c, cold_addr = open(cold, 'rb').read(), int(cold_addr, 0)   # bank 0 above the engine's RAM cells (128K)
        assert (eng_addr <= cold_addr and cold_addr + len(c) <= eng_addr + len(e)) or \
            (cold_addr >= 0xC000 and cold_addr + len(c) <= 0x10000) or \
            (cold_addr >= uilimit and cold_addr + len(c) <= 0x7E80)      # bank 5, between the program and the stacks
        tap += header(3, 'CHESSZX2', len(c), cold_addr, 32768) + block(0xFF, c)
    if image:
        i = open(image, 'rb').read()
        assert cold and (cold_addr + len(c) <= 0xC000 or cold_addr >= 0xC000 + len(i)), 'the image meets the cold text'
        tap += header(3, 'TABLES', len(i), 0xC000, 32768) + block(0xFF, i)
    for b in banks.split(',') if banks else ():
        n, f, *part = b.split(':')
        data = open(f, 'rb').read()
        if part:
            data = data[int(part[0], 0):int(part[0], 0) + int(part[1], 0)]
        assert 1 <= int(n) <= 7 and 0 < len(data) <= 0x4000
        tap += block(int(n), data)
    open(out, 'wb').write(tap)
    print(f"{out}: {len(tap)} bytes (loader {len(prog)}, program {len(u)} at {ui_addr:04X}h, engine {len(e)} at {eng_addr:04X}h"
          + (f", cold text {len(c)} at {cold_addr:04X}h)" if cold else ")"))


if __name__ == '__main__':
    args, opts = sys.argv[1:], {}
    while args and args[0].startswith('--'):
        k, v = args[0][2:], args[1]
        opts[k] = int(v, 0) if k in ('uilimit', 'start') else v
        args = args[2:]
    main(*args, **opts)
