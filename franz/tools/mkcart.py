#!/usr/bin/env python3
"""mkcart.py BOOT COCO CART.rom: a 32 KB cartridge from the boot code and the program (asm/boot.asm, asm/coco.asm).

BOOT and COCO name .bin and .sym files of asm6309.py. The cartridge's upper 16 KB appear at $C000, where the machine starts it, the
whole 32 KB at $8000 once the boot code has switched them on. $FE00 and up cannot be read there."""
import sys

BOTTOM, START, TOP = 0x8000, 0xC000, 0xFE00


def load(name):
    with open(name + '.bin', 'rb') as f:
        image = f.read()
    with open(name + '.sym', encoding='utf-8') as f:
        symbols = {w[1]: int(w[0], 16) for w in map(str.split, f)}
    return image, symbols


def main():
    boot, coco, out = sys.argv[1:]
    code, at = load(boot)
    image, s = load(coco)
    rom = bytearray(b'\xFF' * 0x8000)
    parts = [(s['CODE'], s['CODEEND']), (s['PROG'], s['PROGEND'])]
    assert at['COPIES'] == START + len(code)
    table_size = 7 * 12 + 2
    free = [[START + len(code) + table_size, TOP], [BOTTOM, START]]
    table = bytearray()
    for first, last in parts:
        while first < last:
            block = 0x38 + (first >> 13)
            room = next(r for r in free if r[1] - r[0] > 0)
            n = min(last - first, 0x2000 - (first & 0x1FFF), room[1] - room[0])
            chunk = image[first - s['CODE']:first - s['CODE'] + n]
            assert len(chunk) == n
            rom[room[0] - BOTTOM:room[0] - BOTTOM + n] = chunk
            table += room[0].to_bytes(2, 'big') + (room[0] + n).to_bytes(2, 'big') + bytes([block]) + (0x2000 + (first & 0x1FFF)).to_bytes(2, 'big')
            room[0] += n
            first += n
    table += b'\0\0'
    assert len(table) <= table_size, 'more copies than the table holds'
    rom[START - BOTTOM:START - BOTTOM + len(code)] = code
    rom[START - BOTTOM + len(code):START - BOTTOM + len(code) + len(table)] = table
    with open(out, 'wb') as f:
        f.write(rom)
    print(f'{out}: engine {parts[0][1] - parts[0][0]} bytes, program {parts[1][1] - parts[1][0]}, free {sum(r[1] - r[0] for r in free)}')


if __name__ == '__main__':
    main()
