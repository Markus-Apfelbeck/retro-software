#!/usr/bin/env python3
"""lay.py ENGINE BUILD: the block of the Ace's tape from the engine's files (ENGINE.low, .top, .bin, .net; xaver/engine/tools/net48.py join) and
the program's (BUILD/low.bin, program.bin): BUILD/chess.bin, what belongs at 4000h-4CFFh, 6200h-BFFFh and C700h-F8FFh, one behind the other;
the program's start moves the second and the third to their places"""
import sys

engine, build = sys.argv[1:]
memory = bytearray(0x10000)
for name, at, length in ((f'{engine}.low', 0x6200, None), (f'{engine}.top', 0x7E00, None), (f'{engine}.bin', 0x8100, None), (f'{engine}.net', 0xC700, None),
                         (f'{build}/program.bin', 0x6900, 0x1500), (f'{build}/low.bin', 0x4000, 0xD00)):
    with open(name, 'rb') as f:
        data = f.read()
    assert length in (None, len(data)) and not any(memory[at:at + len(data)]), f'{name} lies on something at {at:04X}h'
    memory[at:at + len(data)] = data
with open(f'{build}/chess.bin', 'wb') as f:
    f.write(memory[0x4000:0x4D00] + memory[0x6200:0xC000] + memory[0xC700:0xF900])
