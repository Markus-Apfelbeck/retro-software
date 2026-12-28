#!/usr/bin/env python3
"""lay48n.py - the two code blocks of the 48K tape whose engine has a network of 16 sums: the program and its words laid into the engine's files.

usage: lay48n.py ENGINE BUILD     ENGINE.low, .top, .bin, .net (xaver/engine/tools/net48.py join16), BUILD/CHESSZXN.BIN, WORDS48N.BIN, KEYS48N.BIN, ui48n.sym
                                  -> BUILD/low48n.bin (6200h-BFFFh), BUILD/high48n.bin (C700h-F8FFh); prints the start address

No byte is laid on another: a word's place must be empty in the engine's files. The key page is spread over the own king's rows, whose files e to h nobody
reads because the views are mirrored: 32 bytes a sum in the page base + 1, C4h-C7h, CCh-CFh .. FCh-FFh, the last one the number of the next page.
"""
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../xaver/engine/tools'))
from net48 import ORDER16  # noqa: E402

LOW, HIGH = (0x6200, 0xC000), (0xC700, 0xF900)
PROGRAM, PROGRAM_END = 0x6900, 0x7E00


def main(engine, build):
    memory = bytearray(0x10000)
    for suffix, at in (('low', 0x6200), ('top', 0x7E00), ('bin', 0x8100), ('net', 0xC700)):
        data = open(f'{engine}.{suffix}', 'rb').read()
        memory[at:at + len(data)] = data
    program = open(f'{build}/CHESSZXN.BIN', 'rb').read()
    assert not any(memory[PROGRAM:PROGRAM_END]) and PROGRAM + len(program) <= PROGRAM_END
    memory[PROGRAM:PROGRAM + len(program)] = program
    words = open(f'{build}/WORDS48N.BIN', 'rb').read()
    for at, byte in enumerate(words, 0x6200):
        if byte and not PROGRAM <= at < PROGRAM_END:
            assert not memory[at], f'a word lies on the engine at {at:04X}h'
            memory[at] = byte
    symbols = open(f'{build}/ui48n.sym').read()
    for name, address in re.findall(r'^(T_\w+): EQU 0x0000([0-9A-F]{4})', symbols, re.M):    # and every word ends where it should
        at = int(address, 16)
        if not PROGRAM <= at < PROGRAM_END and at >= 0x6200:
            end = words.index(0, at - 0x6200) + 0x6200
            assert memory[at:end] == words[at - 0x6200:end - 0x6200], name

    places = [(base + 1 << 8) + low for base in ORDER16 for low in range(0xC4, 0x100) if low & 4]
    for at in places:                             # (what the training left there)
        memory[at] = 0
    keys = open(f'{build}/KEYS48N.BIN', 'rb').read()
    pages = [base + 1 for base in ORDER16]
    text = iter(keys)
    for k, page in enumerate(pages):
        for at in places[32 * k:32 * k + 31]:
            memory[at] = next(text, 0)
        memory[places[32 * k + 31]] = pages[(k + 1) % len(pages)]
    assert next(text, None) is None, 'the key page is too long'
    for name, (first, end) in (('low', LOW), ('high', HIGH)):
        open(f'{build}/{name}48n.bin', 'wb').write(memory[first:end])
    print('0x' + re.search(r'^START: EQU 0x0000([0-9A-F]{4})', symbols, re.M)[1])


if __name__ == '__main__':
    main(*sys.argv[1:])
