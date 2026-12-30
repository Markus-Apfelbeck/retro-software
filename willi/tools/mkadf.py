#!/usr/bin/env python3
"""mkadf: a bootable 880 KB Amiga floppy image (ADF) with the original file system (OFS).

  python3 tools/mkadf.py OUT.adf VOLUME DISKPATH=HOSTFILE ...      e.g. c/willi=build/willi
  python3 tools/mkadf.py --boot=FILE:DISKPATH,... OUT.adf ...      with a boot block of the caller's, 1,024 bytes; its last
                                                                   longs become the numbers of the files' header blocks

Each DISKPATH is a file's place on the disk ("s/startup-sequence"); its directories are made.
The image is reproducible: every date on it is DATE (below), every free byte zero, so the same
files give the same image, byte for byte. It holds only what it is given: no Kickstart, no
Workbench file.

The layout is AmigaDOS's for a double-density disk (The AmigaDOS Manual, 3rd ed., Bantam 1991,
"AmigaDOS Data Structures"; 80 cylinders x 2 heads x 11 sectors of 512 bytes, 1,760 blocks):

  blocks 0-1   the boot block: "DOS\\0" (OFS), its checksum, the root block's number (880), and
               the boot code below, which Kickstart 1.x runs with exec in a6: it finds the
               resident dos.library and returns its initialisation in a0 and 0 in d0
  block 880    the root block (T_HEADER, ST_ROOT): a hash table of 72 entries, the bitmap's
               block, the volume's name and dates
  block 881    the bitmap: one bit for each block from 2 on, set for a free block
  from 882     the directories (ST_USERDIR) and files: a file header (ST_FILE) with up to 72
               data-block numbers, extension blocks (T_LIST) for more, and OFS data blocks of
               488 bytes each with a 24-byte header (T_DATA, the header's block, the sequence
               number, the bytes used, the next data block, the checksum)

A name goes into its directory's hash table at hash(name) (AmigaDOS's, without the
international mode): h = length; for each letter h = (h * 13 + upper(letter)) & 0x7FF; h mod 72.
Names that hash alike are chained through the header's hash_chain. Header and data blocks carry
a checksum at long 5 that makes the sum of the block's 128 longs zero; the boot block's sum,
with each carry added back in, is 0xFFFFFFFF; the bitmap's checksum is its long 0.

Our own code, MIT licence.
"""
import os
import struct
import sys

BLOCKS = 1760
BSIZE = 512
ROOT, BITMAP = 880, 881
HT = 72
T_HEADER, T_DATA, T_LIST = 2, 8, 16
ST_ROOT, ST_USERDIR, ST_FILE = 1, 2, -3
OFS_DATA = BSIZE - 24
DATE = (17895, 0, 0)        # 30 Dec 2026, 00:00: days since 1 Jan 1978, minutes, ticks

# The boot code (GNU as, -m68000):
#       lea     dosname(pc),a1
#       jsr     -96(a6)                 FindResident("dos.library")
#       tst.l   d0
#       beq.s   fail
#       move.l  d0,a0
#       move.l  22(a0),a0               its RT_INIT
#       moveq   #0,d0
#       rts
# fail: moveq   #-1,d0
#       rts
# dosname: .asciz "dos.library"
BOOT_CODE = bytes.fromhex("43fa00184eaeffa04a80670a20402068001670004e7570ff4e75"
                          "646f732e6c69627261727900")


def name_hash(name):
    h = len(name)
    for ch in name.encode("latin-1"):
        h = (h * 13 + (ch - 32 if 97 <= ch <= 122 else ch)) & 0x7FF
    return h % HT


def boot_checksum(bb):
    s = 0
    for (v,) in struct.iter_unpack(">I", bb):
        s += v
        if s > 0xFFFFFFFF:
            s = (s + 1) & 0xFFFFFFFF
    return ~s & 0xFFFFFFFF


def block_checksum(blk, at):
    """The long at index `at` that makes the block's longs sum to zero."""
    struct.pack_into(">I", blk, at * 4, 0)
    s = sum(v for (v,) in struct.iter_unpack(">I", blk)) & 0xFFFFFFFF
    struct.pack_into(">I", blk, at * 4, -s & 0xFFFFFFFF)


def bcpl_name(blk, name, at=432, room=30):
    raw = name.encode("latin-1")
    if not 0 < len(raw) <= room or "/" in name or ":" in name:
        raise SystemExit("mkadf: the name %r is not a valid AmigaDOS name" % name)
    blk[at] = len(raw)
    blk[at + 1:at + 1 + len(raw)] = raw


def put_long(blk, i, v):
    struct.pack_into(">I", blk, i * 4, v & 0xFFFFFFFF)


class Disk:
    def __init__(self, volume):
        self.blocks = [bytearray(BSIZE) for _ in range(BLOCKS)]
        self.used = {0, 1, ROOT, BITMAP}
        self.next_free = BITMAP + 1
        self.dirs = {"": ROOT}                  # path -> its header block
        self.headers = {ROOT: {}}               # dir block -> {name: header block}
        self.volume = volume

    def alloc(self):
        """The next free block after the root, then from the start: the order AmigaDOS's own
        allocator prefers (near the root track first)."""
        for b in list(range(self.next_free, BLOCKS)) + list(range(2, ROOT)):
            if b not in self.used:
                self.used.add(b)
                self.next_free = b + 1
                return b
        raise SystemExit("mkadf: the disk is full")

    def mkdir(self, path):
        if path in self.dirs:
            return self.dirs[path]
        parent_path, name = os.path.split(path)
        parent = self.mkdir(parent_path)
        blk = self.alloc()
        self.dirs[path] = blk
        self.headers[blk] = {}
        self.entry(parent, name, blk)
        b = self.blocks[blk]
        put_long(b, 0, T_HEADER)
        put_long(b, 1, blk)
        put_long(b, 105, DATE[0]); put_long(b, 106, DATE[1]); put_long(b, 107, DATE[2])
        bcpl_name(b, name)
        put_long(b, 125, parent)
        put_long(b, 127, ST_USERDIR)
        return blk

    def entry(self, parent, name, blk):
        if any(n.lower() == name.lower() for n in self.headers[parent]):
            raise SystemExit("mkadf: %s exists twice" % name)
        self.headers[parent][name] = blk

    def add_file(self, path, data):
        parent_path, name = os.path.split(path)
        parent = self.mkdir(parent_path)
        head = self.alloc()
        self.entry(parent, name, head)
        nblocks = (len(data) + OFS_DATA - 1) // OFS_DATA
        data_blocks = []
        # the data blocks: each header's own 72 first, then each extension block's, as the
        # file system lays them out (extension blocks taken as they are needed)
        ext_blocks = []
        for i in range(nblocks):
            if i and i % HT == 0:
                ext_blocks.append(self.alloc())
            data_blocks.append(self.alloc())
        for i, blk in enumerate(data_blocks):
            chunk = data[i * OFS_DATA:(i + 1) * OFS_DATA]
            b = self.blocks[blk]
            put_long(b, 0, T_DATA)
            put_long(b, 1, head)
            put_long(b, 2, i + 1)
            put_long(b, 3, len(chunk))
            put_long(b, 4, data_blocks[i + 1] if i + 1 < len(data_blocks) else 0)
            b[24:24 + len(chunk)] = chunk
            block_checksum(b, 5)
        tables = [head] + ext_blocks
        for t, tblk in enumerate(tables):
            b = self.blocks[tblk]
            mine = data_blocks[t * HT:(t + 1) * HT]
            put_long(b, 0, T_HEADER if t == 0 else T_LIST)
            put_long(b, 1, tblk)
            put_long(b, 2, len(mine))
            for k, d in enumerate(mine):
                put_long(b, 77 - k, d)
            if t == 0:
                put_long(b, 4, data_blocks[0] if data_blocks else 0)
                put_long(b, 81, len(data))
                put_long(b, 105, DATE[0]); put_long(b, 106, DATE[1]); put_long(b, 107, DATE[2])
                bcpl_name(b, name)
                put_long(b, 125, parent)
            else:
                put_long(b, 125, head)
            put_long(b, 126, tables[t + 1] if t + 1 < len(tables) else 0)
            put_long(b, 127, ST_FILE)

    def finish(self, boot_block=None, named=()):
        # the hash tables and chains of every directory, the root's last
        for dblk, entries in self.headers.items():
            chains = {}
            for name in sorted(entries):            # a fixed order: the image is reproducible
                chains.setdefault(name_hash(name), []).append(entries[name])
            d = self.blocks[dblk]
            for h, chain in chains.items():
                put_long(d, 6 + h, chain[0])
                for a, b in zip(chain, chain[1:]):
                    put_long(self.blocks[a], 124, b)
        for dblk in self.headers:
            if dblk != ROOT:
                block_checksum(self.blocks[dblk], 5)
        for blk in self.used:
            b = self.blocks[blk]
            if blk >= 2 and blk not in (ROOT, BITMAP) and struct.unpack_from(">I", b, 0)[0] in (T_HEADER, T_LIST):
                block_checksum(b, 5)
        r = self.blocks[ROOT]
        put_long(r, 0, T_HEADER)
        put_long(r, 3, HT)
        put_long(r, 78, 0xFFFFFFFF)                 # the bitmap is valid
        put_long(r, 79, BITMAP)
        for i in (105, 118, 121):
            put_long(r, i, DATE[0]); put_long(r, i + 1, DATE[1]); put_long(r, i + 2, DATE[2])
        bcpl_name(r, self.volume)
        put_long(r, 127, ST_ROOT)
        block_checksum(r, 5)
        bm = self.blocks[BITMAP]
        for blk in range(2, BLOCKS):
            if blk not in self.used:
                bit = blk - 2
                i = 1 + bit // 32
                v, = struct.unpack_from(">I", bm, i * 4)
                put_long(bm, i, v | (1 << (bit % 32)))
        block_checksum(bm, 0)
        boot = bytearray(boot_block or 1024)
        boot[0:4] = b"DOS\0"
        put_long(boot, 1, 0)
        put_long(boot, 2, ROOT)
        if boot_block:
            for i, path in enumerate(named):
                directory, name = os.path.split(path)
                put_long(boot, 256 - len(named) + i, self.headers[self.dirs[directory]][name])
        else:
            boot[12:12 + len(BOOT_CODE)] = BOOT_CODE
        struct.pack_into(">I", boot, 4, boot_checksum(bytes(boot)))
        self.blocks[0], self.blocks[1] = boot[:512], boot[512:]
        return b"".join(bytes(b) for b in self.blocks)


def read_adf(image):
    """{path: bytes} of an OFS image, every checksum and link verified (the tests' second
    reading, by the way the file system reads it: the hash tables, not the writer's lists)."""
    blk = lambda n: image[n * BSIZE:(n + 1) * BSIZE]
    longs = lambda n: struct.unpack(">128I", blk(n))
    if image[:4] != b"DOS\0" or boot_checksum(image[:1024]) != 0:
        raise ValueError("boot block: no DOS\\0 or a wrong checksum")
    files = {}

    def check(n):
        if sum(longs(n)) & 0xFFFFFFFF:
            raise ValueError("block %d: wrong checksum" % n)

    def walk(dblk, prefix):
        check(dblk)
        for h in range(HT):
            e = longs(dblk)[6 + h]
            while e:
                check(e)
                b, L = blk(e), longs(e)
                name = b[433:433 + b[432]].decode("latin-1")
                if name_hash(name) != h or L[125] != dblk:
                    raise ValueError("%s: wrong hash bucket or parent" % name)
                path = prefix + name
                if L[127] == ST_USERDIR:
                    walk(e, path + "/")
                else:
                    size, out, seq, d = L[81], bytearray(), 1, L[4]
                    while d:
                        check(d)
                        D = longs(d)
                        if D[0] != T_DATA or D[1] != e or D[2] != seq:
                            raise ValueError("%s: data block %d out of order" % (path, d))
                        out += blk(d)[24:24 + D[3]]
                        d, seq = D[4], seq + 1
                    if len(out) != size:
                        raise ValueError("%s: %d bytes in the data blocks, %d in the header" % (path, len(out), size))
                    files[path] = bytes(out)
                e = L[124]
    walk(ROOT, "")
    return files


def main(argv):
    boot, named = None, []
    if len(argv) > 1 and argv[1].startswith("--boot="):
        file, _, paths = argv.pop(1)[7:].rpartition(":")
        with open(file, "rb") as f:
            boot = f.read()
        named = paths.split(",")
        if len(boot) != 1024 or any(boot[1024 - 4 * len(named):]):
            raise SystemExit("mkadf: a boot block has 1,024 bytes, the last free for the files' numbers")
    if len(argv) < 4:
        raise SystemExit(__doc__.split("\n\n")[1])
    disk = Disk(argv[2])
    want = {}
    for spec in argv[3:]:
        path, _, host = spec.partition("=")
        with open(host, "rb") as f:
            data = f.read()
        disk.add_file(path, data)
        want[path] = data
    image = disk.finish(boot, named)
    if {p.lower(): d for p, d in read_adf(image).items()} != {p.lower(): d for p, d in want.items()}:
        raise SystemExit("mkadf: the image does not read back as written")
    with open(argv[1], "wb") as f:
        f.write(image)
    print("mkadf: %s: %d files, %d of %d blocks used" % (argv[1], len(want), len(disk.used), BLOCKS))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
