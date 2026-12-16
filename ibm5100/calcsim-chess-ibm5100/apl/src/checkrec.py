#!/usr/bin/env python3
"""Checks a workspace file's records as the 5100 wrote them (CHESSAPL.rec: KIND SEQ DATAKIND CRC HEX a line).

- the header record: file type X'07' (APL saved workspace), the file number, the size in KB, the workspace ID;
- the data records 1 .. n in sequence, each with a CRC that agrees with its bytes (CRC-16/CCITT over the type byte
  and the 512 bytes), the last one written again as the end-of-data record (X'42');
- the rest of the file as APL's )MARK left it: copies of the marked header with the CRC X'0000'.

usage: checkrec.py FILE.rec FILE-NUMBER WORKSPACE-ID
"""
import sys

CODE = {chr(65 + i): 1 + i for i in range(26)}
CODE.update({str(i): 0x1B + i for i in range(10)})


def crc(bs):
    c = 0xFFFF
    for b in bs:
        c ^= b << 8
        for _ in range(8):
            c = ((c << 1) ^ 0x1021) & 0xFFFF if c & 0x8000 else (c << 1) & 0xFFFF
    return c


path, number, wsid = sys.argv[1], int(sys.argv[2]), sys.argv[3]
recs = []
for line in open(path):
    k, s, dk, c, data = line.split()
    recs.append((int(k, 16), int(s, 16), int(dk, 16), int(c, 16), bytes.fromhex(data)))
k, s, dk, c, head = recs[0]
assert (k, s, dk) == (0x81, 0, 0x81) and crc(bytes([dk]) + head) == c, "the header record"
assert head[0] == 0x07 and int.from_bytes(head[1:3], 'big') == number, "type X'07', file %d" % number
kb = int.from_bytes(head[3:5], 'big')
assert len(recs) == 1 + 2 * kb, "%d KB: %d records" % (kb, 1 + 2 * kb)
assert head[128:128 + len(wsid)] == bytes(CODE[ch] for ch in wsid), "the workspace ID"
n = 0
for i, (k, s, dk, c, data) in enumerate(recs[1:], 1):
    assert (k, s) == (0x18, i), "record %d: the format record" % i
    if dk == 0x42:
        n = i - 1
        assert data == recs[i - 1][4] and crc(bytes([dk]) + data) == c, "the end-of-data record"
        break
    assert dk == 0x18 and crc(bytes([dk]) + data) == c, "data record %d" % i
marked = bytearray(512)
marked[1:3], marked[3:5] = number.to_bytes(2, 'big'), kb.to_bytes(2, 'big')
for k, s, dk, c, data in recs[n + 2:]:
    assert (dk, c, data) == (0x18, 0, bytes(marked)), "a )MARK filler record"
print(f"{path}: file {number}, type X'07' (APL workspace {wsid}), {kb} KB, {n} data records "
      f"({n * 512} bytes), all CRCs good, {len(recs) - n - 2} )MARK records")
