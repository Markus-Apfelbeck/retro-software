"""The disk and its texts: every line fits 40 columns, the directory names the seven files, and each binary has its AMSDOS header and its bytes."""
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DISK = os.path.join(ROOT, "build", "calcsim-chess-cpc-2026.1-alpha.1.dsk")
BINARIES = {"CHESS.BIN": 0x8100, "ENGINE.BIN": 0x0100, "NET1.BIN": 0x4000, "NET2.BIN": 0x4000, "CACHE.BIN": 0x4000}


def sectors(image):
    """The 40 tracks' sectors C1h to C9h in the order of their numbers, as one run of bytes."""
    assert image[:34] == b"EXTENDED CPC DSK File\r\nDisk-Info\r\n" and image[0x30] == 40 and image[0x31] == 1
    out, at = bytearray(), 256
    for track in range(40):
        head = image[at:at + 256]
        assert head[:12] == b"Track-Info\r\n" and head[0x10] == track and head[0x15] == 9
        ids = [head[0x18 + 8 * i + 2] for i in range(9)]
        assert sorted(ids) == list(range(0xC1, 0xCA)), ids
        data = {number: image[at + 256 + 512 * i:at + 768 + 512 * i] for i, number in enumerate(ids)}
        out += b"".join(data[n] for n in sorted(ids))
        at += 256 * image[0x34 + track]
    return bytes(out)


def files(data):
    """Name -> bytes, from the CP/M directory in the first two blocks of 1 KB."""
    parts = {}
    for at in range(0, 2048, 32):
        e = data[at:at + 32]
        if e[0] == 0xE5:
            continue
        name = e[1:9].decode().strip() + "." + bytes(c & 0x7F for c in e[9:12]).decode().strip()
        blocks = b"".join(data[b * 1024:b * 1024 + 1024] for b in e[16:32] if b)
        parts.setdefault(name, {})[e[12]] = blocks[:128 * e[15]]
    return {n: b"".join(p[k] for k in sorted(p)) for n, p in parts.items()}


class Disk(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(DISK, "rb") as f:
            cls.files = files(sectors(f.read()))

    def test_names(self):
        self.assertEqual(set(self.files), set(BINARIES) | {"README.BAS", "LIES.BAS"})

    def test_binaries(self):
        for name, load in BINARIES.items():
            with open(os.path.join(ROOT, "build", name), "rb") as f:
                want = f.read()
            got = self.files[name]
            self.assertEqual(int.from_bytes(got[67:69], "little"), sum(got[:67]), name)      # AMSDOS takes a header by this sum
            self.assertEqual((got[18], int.from_bytes(got[21:23], "little"), int.from_bytes(got[64:67], "little")), (2, load, len(want)), name)
            self.assertEqual(got[128:128 + len(want)], want, name)

    def test_texts(self):
        for text, name in (("README-EN.txt", "README.BAS"), ("LIES-DE.txt", "LIES.BAS")):
            path = os.path.join(ROOT, "texts", text)
            with open(path, encoding="utf-8") as f:
                self.assertLessEqual(max(len(line.rstrip("\n")) for line in f), 40, text)
            with tempfile.TemporaryDirectory() as d:
                out = os.path.join(d, "t.bas")
                subprocess.run([sys.executable, os.path.join(ROOT, "tools", "textbas.py"), path, out], check=True)
                with open(out, "rb") as f:
                    want = f.read()
            self.assertEqual(self.files[name][:len(want)], want, name)


if __name__ == "__main__":
    unittest.main()
