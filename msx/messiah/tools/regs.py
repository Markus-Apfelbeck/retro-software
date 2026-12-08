#!/usr/bin/env python3
"""Run the driver's reference model over an arrangement; write the register writes of every frame.

    python3 regs.py <streams.json> <out.regs> [seconds]

The .regs file: per frame a u16 LE count n, then n pairs (tag, value): tag 00-3F a YM2413 register,
40-4F a PSG register. The renderer (render.ts) and the Z80 check (driver-check.ts) read it. MIT.
"""
import json
import struct
import sys

import driver

a = json.load(open(sys.argv[1]))
limit = round(float(sys.argv[3]) * driver.FPS) if len(sys.argv) > 3 else None
out = bytearray()
frames = writes = 0
for fw in driver.run([bytes(s) for s in a['streams']], a['level'], None):
    out += struct.pack('<H', len(fw))
    for chip, reg, val in fw:
        out += bytes((reg if chip == 'fm' else 0x40 | reg, val))
    frames += 1
    writes += len(fw)
    if limit and frames >= limit:
        break
# two seconds of the release after the last note
for _ in range(round(2 * driver.FPS)):
    out += struct.pack('<H', 0)
    frames += 1
open(sys.argv[2], 'wb').write(out)
print(json.dumps({'frames': frames, 'seconds': round(frames / driver.FPS, 2), 'writes': writes,
                  'max_writes_a_frame': None}))
