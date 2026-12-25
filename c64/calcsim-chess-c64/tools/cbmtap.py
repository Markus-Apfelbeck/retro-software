#!/usr/bin/env python3
"""cbmtap: a PRG as a TAP image (VICE's TAP version 1), written as the machine's own KERNAL SAVEs a program.

usage: cbmtap.py pet|vc20|c64 NAME FILE.prg OUT.tap

The Commodore tape format (Commodore, "PET/CBM" and "VIC-20 Programmer's Reference Guide", the cassette chapters;
the same encoding on every 8-bit Commodore): a leader of short pulses, the countdown $89 ... $81, the 192-byte header
(type 1, start, end, the name padded with spaces), its XOR checksum, an end mark; the header once more after a short
leader and the countdown $09 ... $01; then the program in the same two copies. A byte is a long and a medium pulse,
then per bit (low first) short+medium for 0, medium+short for 1, then the odd parity bit the same way. Pulse lengths,
leaders and pauses as the machines' own SAVE writes them (measured on a PET 2001 and a PAL VIC-20, the C64's KERNAL
having the VIC-20's tape code): in machine cycles.

TAP v1: "C64-TAPE-RAW", version 1, the platform (0 C64, 1 VIC-20, 3 PET), the video standard (0 PAL), a reserved byte, the
data length; then each pulse as cycles / 8 in one byte, or 0 and three bytes of cycles for a longer one. Rounding to
the 8-cycle grid carries its remainder into the next pulse, so the tape's time never drifts. No date or path enters
the image: the same PRG always gives the same bytes.
"""
import sys

WRITING = {  # short, medium, long, pause, header leader, data leader (cycles; pulses)
    'pet': (360, 512, 680, 13_961, 27_135, 5_375),
    'vc20': (352, 504, 672, 391_746, 27_136, 5_376),
}
WRITING['c64'] = WRITING['vc20']      # the C64's KERNAL has the VIC-20's tape code
PLATFORM = {'pet': 3, 'vc20': 1, 'c64': 0}
SECOND_LEADER = 79


def pulses(machine, name, prg):
    s, m, l, pause, lh, ld = WRITING[machine]
    start = prg[0] | prg[1] << 8
    data = prg[2:]
    end = start + len(data)
    assert end <= 0x10000
    head = bytearray(b' ' * 192)
    head[0] = 1
    head[1:5] = bytes([start & 0xff, start >> 8, end & 0xff, (end >> 8) & 0xff])
    nm = name.upper().encode('ascii')[:16]
    head[5:5 + len(nm)] = nm
    out = []

    def byte(v):
        out.extend((l, m))
        ones = 0
        for n in range(8):
            b = (v >> n) & 1
            ones += b
            out.extend((m, s) if b else (s, m))
        out.extend((m, s) if ones % 2 == 0 else (s, m))

    def copy(block, leader, second):
        out.extend([s] * leader)
        top = 0x09 if second else 0x89
        for c in range(9):
            byte(top - c)
        x = 0
        for v in block:
            byte(v)
            x ^= v
        byte(x)
        if not second:
            out.extend((l, s))

    copy(head, lh, False)
    copy(head, SECOND_LEADER, True)
    out.append(pause)
    copy(data, ld, False)
    copy(data, SECOND_LEADER, True)
    out.append(pause)
    return out


def tap(machine, ps):
    body = bytearray()
    carry = 0.0
    for p in ps:
        want = p + carry
        v = int(want / 8 + 0.5)
        if 1 <= v <= 255:
            body.append(v)
            carry = want - v * 8
        else:
            o = max(1, int(want + 0.5))
            body += bytes([0, o & 0xff, (o >> 8) & 0xff, (o >> 16) & 0xff])
            carry = want - o
    hdr = b'C64-TAPE-RAW' + bytes([1, PLATFORM[machine], 0, 0]) + len(body).to_bytes(4, 'little')
    return hdr + bytes(body)


if __name__ == '__main__':
    machine, name, src, dst = sys.argv[1:5]
    open(dst, 'wb').write(tap(machine, pulses(machine, name, open(src, 'rb').read())))
