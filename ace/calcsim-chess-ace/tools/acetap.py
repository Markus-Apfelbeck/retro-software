#!/usr/bin/env python3
"""acetap.py OUT.tap NAME FILE.bin ADDRESS [NAME FILE.bin ADDRESS ...]: bytes files for the Jupiter Ace's BLOAD as a tape image.
A block: its length, low byte first; the bytes; the exclusive or of the bytes. No flag byte. The header has 25 bytes: 20h for a bytes file, ten characters of
name, length, address, and five words that a bytes file leaves as blanks."""
import struct
import sys


def block(data):
    x = 0
    for b in data:
        x ^= b
    return struct.pack('<H', len(data) + 1) + data + bytes([x])


def bytes_file(name, data, address):
    n = name.encode('ascii')
    if not 1 <= len(n) <= 10 or b' ' in n:
        raise SystemExit(f'{name}: one to ten characters, no blank')
    if not data or address + len(data) > 0x10000:
        raise SystemExit(f'{name}: {len(data)} bytes at {address:04X}h do not fit')
    head = b'\x20' + n.ljust(10) + struct.pack('<HH', len(data), address) + b' ' * 10
    return block(head) + block(data)


if __name__ == '__main__':
    out, rest = sys.argv[1], sys.argv[2:]
    if not rest or len(rest) % 3:
        raise SystemExit(__doc__)
    tape = b''
    for i in range(0, len(rest), 3):
        with open(rest[i + 1], 'rb') as f:
            tape += bytes_file(rest[i], f.read(), int(rest[i + 2], 0))
    with open(out, 'wb') as f:
        f.write(tape)
    print(f'{out}: {len(tape)} bytes, {len(rest) // 3} files')
