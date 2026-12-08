#!/usr/bin/env python3
"""mktape5100: BASIC programs -> an IBM 5100 data cartridge image, built from the program text alone.

Each program becomes a BASIC source file (file type 3), as the 5100 writes it with `SAVE n,SOURCE,'ID'` on a tape
marked with `MARK k,1,n`:
- the header record (X'81'): type 3, file number, size in KB; the file ID (17 characters) at byte 128, the first and
  the last line number at 146 (`0010,9080`), X'0144' at 202 (as the 5100 writes it);
- the lines as the 5100 lists them, in 5100 display code, each ending with X'E3', one stream over 512-byte data
  records, the last padded with X'FF'; the 5100's spelling: THEN as GOTO, <> <= >= < > as their single characters,
  a blank after RETURN, STOP, a bare PRINT and NEXT with a one-letter variable;
- the last data record written once more as the end-of-data record (X'42');
- the rest of the file as MARK left it: copies of the marked header (type 0), their CRC as if they were headers;
- after the last file, the end-of-marked-tape header (type X'FF').
The records were compared byte for byte with a cartridge the 5100 model wrote with IBM's ROS (see the README).

The image is the tape container `IBM51XX-TAPE 1` of the project's IBM 5100 emulator: a text line, the SAFE flag, then
each track's recorded stretches as (first cell, cell count, the cells' bits packed most significant first), u32
big-endian. The format track and the data track are FM cells laid out from the load point, one format record and its
data record after another.

usage: mktape5100.py OUT.tape [--records OUT.txt] FILE.BAS:ID[:K] ... [IMAGE.bin:DUMP[:K]] ... [FILE.rec:RECORDS] ...

A FILE.bin:DUMP entry is a storage dump file (type X'48') of a machine-code image, as DCP1's C CMD 9 writes it.

A FILE.rec:RECORDS entry is a file the 5100 wrote itself, copied record for record: one line a record,
`KIND SEQ DATAKIND CRC HEX` (hexadecimal; CRC is the record's CRC as the 5100 wrote it: APL's `)MARK` leaves its
filler records with X'0000'). An APL workspace saved with `)SAVE` is such a file: its content is the APL
interpreter's own storage image, which only the 5100 itself can produce.
"""
import sys

CELLS_PER_INCH = 800
TAPE_CELLS = 300 * 12 * CELLS_PER_INCH
LOAD_POINT = 18 * CELLS_PER_INCH + 36 * CELLS_PER_INCH
CHUNK = 4096
SYNC, HEADER, DATA, END = 0xE7, 0x81, 0x18, 0x42

CODE = {' ': 0x00, '$': 0x72, "'": 0x37, '(': 0x55, ')': 0x56, '*': 0x3C, '+': 0x26, ',': 0x2B, '-': 0x52,
        '.': 0x2C, '/': 0x25, ':': 0x58, ';': 0x57, '=': 0x4C, '<': 0x4A, '>': 0x4E, '?': 0x4F}
CODE.update({chr(65 + i): 1 + i for i in range(26)})
CODE.update({str(i): 0x1B + i for i in range(10)})
NE, LE, GE = 0x4F, 0x4B, 0x4D
del CODE['?']


def crc(bs):
    c = 0xFFFF
    for b in bs:
        c ^= b << 8
        for _ in range(8):
            c = ((c << 1) ^ 0x1021) & 0xFFFF if c & 0x8000 else (c << 1) & 0xFFFF
    return c


def listed(line):
    """A typed line as the 5100 lists it (and writes it to a source file)."""
    num, stmt = line[:4], line[5:]
    out = []
    i, q = 0, False
    s = stmt
    if not s.startswith('REM') and not s.startswith('DATA'):
        s = s.replace(' THEN ', ' GOTO ')
    while i < len(s):
        c = s[i]
        if c == "'":
            q = not q
        if not q and s.startswith('<>', i):
            out.append(NE); i += 2; continue
        if not q and s.startswith('<=', i):
            out.append(LE); i += 2; continue
        if not q and s.startswith('>=', i):
            out.append(GE); i += 2; continue
        out.append(CODE[c]); i += 1
    words = stmt.split(' ')
    if stmt in ('RETURN', 'STOP', 'PRINT') or (words[0] == 'NEXT' and len(stmt) == 6):
        out.append(0x00)
    return bytes(CODE[c] for c in num) + b'\x00' + bytes(out)


def dump_records(image, number, kb):
    """A DCP1 storage dump file (type X'48', as C CMD 9 writes it): the image's bytes in 512-byte data records
    (the image is a whole number of records), the last record once more as the end-of-data record, MARK's records
    for the rest. C CMD 8 loads it at the MEM@ the user gives."""
    assert len(image) % 512 == 0, "a storage dump image is a whole number of 512-byte records"
    data = [image[i:i + 512] for i in range(0, len(image), 512)]
    n_rec = 2 * kb
    if len(data) + 1 > n_rec:
        raise SystemExit(f"file {number}: {len(data) + 1} records do not fit in {kb} KB")
    head = bytearray(512)
    head[0], head[1:3], head[3:5] = 0x48, number.to_bytes(2, 'big'), kb.to_bytes(2, 'big')
    marked = bytearray(512)
    marked[1:3], marked[3:5] = number.to_bytes(2, 'big'), kb.to_bytes(2, 'big')
    recs = [(HEADER, 0, HEADER, bytes(head), None)]
    for k, d in enumerate(data, 1):
        recs.append((DATA, k, DATA, d, None))
    recs.append((DATA, len(data) + 1, END, data[-1], None))
    for k in range(len(data) + 2, n_rec + 1):
        recs.append((DATA, k, DATA, bytes(marked), HEADER))
    return recs


def verbatim_records(path, number):
    """A file the 5100 wrote, record for record (see the module notes). Returns the records and the size in KB."""
    recs = []
    for line in open(path):
        kind, seq, dk, c, data = line.split()
        recs.append((int(kind, 16), int(seq, 16), int(dk, 16), bytes.fromhex(data), ('=', int(c, 16))))
    head = recs[0][3]
    assert recs[0][0] == HEADER and int.from_bytes(head[1:3], 'big') == number, "the header of file %d" % number
    return recs, int.from_bytes(head[3:5], 'big')


def source_records(text, number, kb, ident):
    lines = [l for l in text.splitlines() if l.strip()]
    stream = b''.join(listed(l) + b'\xe3' for l in lines)
    data = [stream[i:i + 512] for i in range(0, len(stream), 512)]
    data[-1] = data[-1] + b'\xff' * (512 - len(data[-1]))
    n_rec = 2 * kb
    if len(data) + 1 > n_rec:
        raise SystemExit(f"file {number}: {len(data) + 1} records do not fit in {kb} KB")
    head = bytearray(512)
    head[0], head[1:3], head[3:5] = 3, number.to_bytes(2, 'big'), kb.to_bytes(2, 'big')
    idb = bytes(CODE[c] for c in ident.ljust(17)[:17])
    head[128:145] = idb
    head[146:150] = bytes(CODE[c] for c in lines[0][:4])
    head[150] = CODE[',']
    head[151:155] = bytes(CODE[c] for c in lines[-1][:4])
    head[202:204] = b'\x01\x44'
    marked = bytearray(512)
    marked[1:3], marked[3:5] = number.to_bytes(2, 'big'), kb.to_bytes(2, 'big')
    recs = [(HEADER, 0, HEADER, bytes(head), None)]
    for k, d in enumerate(data, 1):
        recs.append((DATA, k, DATA, d, None))
    recs.append((DATA, len(data) + 1, END, data[-1], None))
    for k in range(len(data) + 2, n_rec + 1):
        recs.append((DATA, k, DATA, bytes(marked), HEADER))   # MARK's record: its CRC as if it were a header
    return recs


class Tape:
    def __init__(self):
        self.tracks = [dict(), dict()]   # cell -> bit

    def write(self, ch, cell, bs):
        t = self.tracks[ch]
        for b in bs:
            for k in range(7, -1, -1):
                t[cell] = (b >> k) & 1
                cell += 1
        return cell

    def lay(self, at, kind, seq, data_kind, data, crc_kind=None):
        f = b'\x55' * 251 + bytes([0, 0, SYNC, kind]) + seq.to_bytes(2, 'big') + bytes(29) + bytes([kind, SYNC, 0, 0])
        end = self.write(0, at, f)
        body = data[:512] + bytes(512 - len(data[:512]))
        if isinstance(crc_kind, tuple):
            c = crc_kind[1]   # a record the 5100 wrote: its CRC as written
        else:
            c = crc(bytes([crc_kind if crc_kind is not None else data_kind]) + body)
        d = bytes([0, 0, SYNC, data_kind]) + body + c.to_bytes(2, 'big') + bytes(2)
        d_end = self.write(1, end - 16, d)
        return d_end + 64

    def image(self):
        out = bytearray(b'IBM51XX-TAPE 1\n')
        out.append(0)   # not SAFE
        for ch in range(2):
            t = self.tracks[ch]
            cells = sorted(t)
            runs = []
            for c in cells:
                if runs and runs[-1][0] + runs[-1][1] == c:
                    runs[-1][1] += 1
                else:
                    runs.append([c, 1])
            out += len(runs).to_bytes(4, 'big')
            for s, n in runs:
                out += s.to_bytes(4, 'big') + n.to_bytes(4, 'big')
                acc = 0
                for i in range(n):
                    if t[s + i]:
                        acc |= 0x80 >> (i % 8)
                    if i % 8 == 7 or i == n - 1:
                        out.append(acc)
                        acc = 0
        return bytes(out)


def main():
    a = sys.argv[1:]
    out = a.pop(0)
    rec_out = None
    if a and a[0] == '--records':
        a.pop(0)
        rec_out = a.pop(0)
    recs = []
    last_kb = 0
    for n, spec in enumerate(a, 1):
        parts = spec.split(':')
        path, ident = parts[0], parts[1]
        if ident == 'RECORDS':
            r, kb = verbatim_records(path, n)
            recs += r
            last_kb = kb
            continue
        if ident == 'DUMP':
            image = open(path, 'rb').read()
            kb = int(parts[2]) if len(parts) > 2 else (len(image) // 512 + 2) // 2
            recs += dump_records(image, n, kb)
            last_kb = kb
            continue
        text = open(path).read()
        kb = int(parts[2]) if len(parts) > 2 else None
        if kb is None:
            size = sum(len(listed(l)) + 1 for l in text.splitlines() if l.strip())
            kb = (size + 511) // 512 // 2 + 1
        recs += source_records(text, n, kb, ident)
        last_kb = kb
    endh = bytearray(512)
    endh[0], endh[1:3], endh[3:5] = 0xFF, (len(a) + 1).to_bytes(2, 'big'), last_kb.to_bytes(2, 'big')
    recs.append((HEADER, 0, HEADER, bytes(endh), None))
    t = Tape()
    at = LOAD_POINT + 2 * CELLS_PER_INCH
    for kind, seq, dk, data, ck in recs:
        at = t.lay(at, kind, seq, dk, data, ck)
    open(out, 'wb').write(t.image())
    if rec_out:
        with open(rec_out, 'w') as f:
            for kind, seq, dk, data, ck in recs:
                f.write(f"{kind:02X} {seq:04X} {dk:02X} {data.hex().upper()}\n")
    print(f"{out}: {len(recs)} records, {len(a)} files")


if __name__ == '__main__':
    main()
