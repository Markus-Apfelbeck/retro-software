#!/usr/bin/env python3
"""floppy.py CSCHESS.EXE KARL.EXE OUT.img: the release as a 1.44 MB floppy with both programs, README.TXT in four languages, LICENSE.TXT
and NOTICE.TXT, the terms of the few parts of the compiler's runtime that the linker puts into both programs.

A FAT12 volume as MS-DOS formats it (80 tracks, 2 sides, 18 sectors), written here byte by byte with fixed dates, so that the same
programs always give the same image. The boot sector only says that the disk does not start a system. Every version has a serial
number of its own, made from its version number (serial()), so that the disks of two versions are not one volume by name and number.
Our own code, MIT licence.
"""
import pathlib
import re
import struct
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import version  # noqa: E402

SECTOR, SECTORS, FAT_SECTORS, ROOT_ENTRIES = 512, 2880, 9, 224
RELEASED = 2027, 1, 2           # year, month and day of the release
DATE = (RELEASED[0] - 1980) << 9 | RELEASED[1] << 5 | RELEASED[2]        # at 12:00
TIME = 12 << 11
DATA = 1 + 2 * FAT_SECTORS + ROOT_ENTRIES * 32 // SECTOR


def serial(name):
    """The volume's serial number for a version, "2026.1" or "2026.1.3": the year, the number and the correction plus 1, as
    hexadecimal digits that read like it. 2026.1 gives 2026-1001, the number that its released floppy has. From 2027 on
    the year has two digits and a month follows: 27.1 gives 2027-1001 and 27.1.1 gives 2027-1002; 27.1.rc,
    the candidate before 27.1, gives 2027-1000."""
    m = re.fullmatch(r"(\d\d)\.(\d+)\.rc", name)
    if m and 1 <= int(m[2]) <= 12:
        return int("20" + m[1], 16) << 16 | int(m[2]) << 12
    m = re.fullmatch(r"((?:20)?\d\d)\.(\d+)(?:\.(\d+))?", name)
    if not m or not 1 <= int(m[2]) <= (15 if len(m[1]) == 4 else 12) or int(m[3] or 0) > 0xFFE:
        raise SystemExit("floppy: no serial number for the version %s" % name)
    return int("20" + m[1][-2:], 16) << 16 | int(m[2]) << 12 | int(m[3] or 0) + 1


def text(path, page="ascii"):
    """A text file with the release's name in it, lines ended and letters coded as Notepad wants them."""
    s = path.read_text(encoding="utf-8")
    for name, value in version.words().items():
        s = s.replace("@%s@" % name, value)
    return s.replace("\n", "\r\n").encode(page)


def boot():
    message = b"This disk holds no system. Take it out and press a key.\r\n\0"
    # print the message letter by letter (BIOS interrupt 10h), wait for a key (16h), start anew (19h)
    code = bytes.fromhex("31c0 8ed8 bc007c be607c ac 08c0 7409 b40e bb0700 cd10 ebf2 31c0 cd16 cd19")      # the message is at 7C60h
    assert len(code) <= 34
    head = b"\xeb\x3c\x90" + b"CALCSIM " + struct.pack("<HBHBHHBHHHII", SECTOR, 1, 1, 2, ROOT_ENTRIES, SECTORS, 0xF0, FAT_SECTORS, 18, 2, 0, 0)
    head += struct.pack("<BBBI", 0, 0, 0x29, serial(version.words()["VERSION"])) + b"CSCHESS    " + b"FAT12   "
    assert len(head) == 62
    return (head + code.ljust(34, b"\0") + message).ljust(510, b"\0") + b"\x55\xaa"


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    files = [("CSCHESS EXE", pathlib.Path(sys.argv[1]).read_bytes()), ("KARL    EXE", pathlib.Path(sys.argv[2]).read_bytes()),
             ("README  TXT", text(HERE / "README.TXT")), ("LIESMICHTXT", text(HERE / "LIESMICH.TXT", "cp1252")),
             ("LISEZMOITXT", text(HERE / "LISEZMOI.TXT", "cp1252")), ("README_JTXT", text(HERE / "README_J.TXT", "cp932")),
             ("LICENSE TXT", text(HERE.parent / "LICENSE")),
             ("NOTICE  TXT", text(HERE / "NOTICE.TXT"))]
    fat = [0xFF0, 0xFFF]
    root = struct.pack("<11sB10sHHHI", b"CSCHESS    ", 0x08, bytes(10), TIME, DATE, 0, 0)
    data = b""
    for name, content in files:
        n = (len(content) + SECTOR - 1) // SECTOR       # clusters of one sector
        first = len(fat)
        fat += [first + i + 1 for i in range(n - 1)] + [0xFFF]
        root += struct.pack("<11sB10sHHHI", name.encode(), 0x20, bytes(10), TIME, DATE, first, len(content))
        data += content.ljust(n * SECTOR, b"\0")
    if DATA * SECTOR + len(data) > SECTORS * SECTOR:
        raise SystemExit("floppy: the files do not fit")
    fat += [0] * (len(fat) % 2)
    packed = b"".join(bytes((a & 255, a >> 8 | (b & 15) << 4, b >> 4)) for a, b in zip(fat[::2], fat[1::2])).ljust(FAT_SECTORS * SECTOR, b"\0")
    image = boot() + packed * 2 + root.ljust(ROOT_ENTRIES * 32, b"\0") + data
    pathlib.Path(sys.argv[3]).write_bytes(image.ljust(SECTORS * SECTOR, b"\0"))


if __name__ == "__main__":
    main()
