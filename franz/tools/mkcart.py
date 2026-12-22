#!/usr/bin/env python3
"""mkcart.py [--upper-first] BOOT COCO PICTURES CART.rom: a 32 KB cartridge from the boot code and the program (asm/boot.asm, asm/coco.asm).

BOOT, COCO and PICTURES name .bin and .sym files of asm6309.py (boot.asm, coco.asm, pictures.asm). The cartridge's upper 16 KB appear at $C000, where the machine starts it, the
whole 32 KB at $8000 once the boot code has switched them on. $FE00 and up cannot be read there.

The file has the halves in the order of their addresses, $8000 first. --upper-first writes the half for $C000 first, the order in which
some Program Paks were dumped; what the processor sees is the same."""
import sys

BOTTOM, START, TOP = 0x8000, 0xC000, 0xFE00


def load(name):
    with open(name + '.bin', 'rb') as f:
        image = f.read()
    with open(name + '.sym', encoding='utf-8') as f:
        symbols = {w[1]: int(w[0], 16) for w in map(str.split, f)}
    return image, symbols


def main():
    arguments = sys.argv[1:]
    upper_first = arguments[0] == '--upper-first'
    boot, coco, pictures, out = arguments[upper_first:]
    code, at = load(boot)
    image, s = load(coco)
    rom = bytearray(b'\xFF' * 0x8000)
    drawn, _ = load(pictures)
    # what, where in the 64 KB of its map, the first block of that map's $0000 (the pictures: block $34 at $A000)
    parts = [(image[:s['CODEEND'] - s['CODE']], s['CODE'], 0x38), (image[s['PROG'] - s['CODE']:s['PROGEND'] - s['CODE']], s['PROG'], 0x38),
             (drawn, 0xA000, 0x34 - 5)]
    assert at['COPIES'] == START + len(code)
    table_size = 7 * 12 + 2
    free = [[START + len(code) + table_size, TOP], [BOTTOM, START]]
    table = bytearray()
    for data, first, base in parts:
        while data:
            block = base + (first >> 13)
            room = next(r for r in free if r[1] - r[0] > 0)
            n = min(len(data), 0x2000 - (first & 0x1FFF), room[1] - room[0])
            rom[room[0] - BOTTOM:room[0] - BOTTOM + n] = data[:n]
            data = data[n:]
            table += room[0].to_bytes(2, 'big') + (room[0] + n).to_bytes(2, 'big') + bytes([block]) + (0x2000 + (first & 0x1FFF)).to_bytes(2, 'big')
            room[0] += n
            first += n
    table += b'\0\0'
    assert len(table) <= table_size, 'more copies than the table holds'
    rom[START - BOTTOM:START - BOTTOM + len(code)] = code
    rom[START - BOTTOM + len(code):START - BOTTOM + len(code) + len(table)] = table
    with open(out, 'wb') as f:
        f.write(rom[0x4000:] + rom[:0x4000] if upper_first else rom)
    print(f'{out}: engine {len(parts[0][0])} bytes, program {len(parts[1][0])}, pictures {len(drawn)}, free {sum(r[1] - r[0] for r in free)}')


if __name__ == '__main__':
    main()
