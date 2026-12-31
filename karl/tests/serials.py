#!/usr/bin/env python3
"""serials.py [FLOPPY.img]: no two versions of the Windows NT floppy share a serial number.

A precaution, not the cure of a fault that was seen: Windows NT 4.0, in the project's emulated machine, showed the right files when
the floppy of 2026.1 was changed for one of 2026.2 with the same label and number, at the command prompt. CHANGELOG.md is the
list of what has been released: each release has a heading "## ..., in CalcSim Chess Windows NT 2026.1 (25 December 2026)", and
what comes after the last one stands under "## After 2026.1 (not released)". So this fails when
  - two released versions give the same number;
  - there are changes after a release, but version.h still has a released version, or one that gives a released one's number;
  - there are none, but version.h has not the last released version;
  - VERSION and VERSION_NUMBERS in version.h differ;
  - FLOPPY.img, if given, has another number in its boot sector than version.h gives.

Our own code, MIT licence.
"""
import pathlib
import re
import struct
import sys

HERE = pathlib.Path(__file__).resolve().parent.parent
sys.path[:0] = [str(HERE), str(HERE / "window")]
import floppy  # noqa: E402


def faults(changelog, header, image=None):
    """What is wrong, as a list of sentences."""
    found = []
    released = re.findall(r"^## .*\bin CalcSim Chess Windows NT (\S+) \(", changelog, re.M)
    now = re.search(r'^#define VERSION "([^"]+)"', header, re.M).group(1)
    numbers = re.search(r"^#define VERSION_NUMBERS (\S+)", header, re.M).group(1)
    if not released:
        return ["CHANGELOG.md names no released version"]
    owner = {}
    for v in released:
        if floppy.serial(v) not in owner:
            owner[floppy.serial(v)] = v
        else:
            found.append("the released versions %s and %s have one serial number" % (owner[floppy.serial(v)], v))
    if re.search(r"^## After .*\(not released\)", changelog, re.M):
        if floppy.serial(now) in owner:
            found.append("there are changes after the release, but version %s has the serial number of %s" % (now, owner[floppy.serial(now)]))
    elif now != released[0]:
        found.append("version.h says %s, but the last release in CHANGELOG.md is %s" % (now, released[0]))
    if numbers.split(",") != (now.replace(".rc", ".0").split(".") + ["0", "0"])[:4]:
        found.append("VERSION is %s, but VERSION_NUMBERS %s" % (now, numbers))
    if image is not None and struct.unpack_from("<I", image, 39)[0] != floppy.serial(now):
        found.append("the floppy has the serial number %08x, not version %s's %08x" % (struct.unpack_from("<I", image, 39)[0], now, floppy.serial(now)))
    return found


def planted():
    """The check has to see each of these; the good ones are right as they are."""
    one, two = "## After 2026.1 (not released)\n", "## K, in CalcSim Chess Windows NT 2026.1 (25 December 2026)\n"
    head = '#define VERSION "%s"\n#define VERSION_NUMBERS %s\n'
    disk = lambda n: bytes(39) + struct.pack("<I", n) + bytes(469)
    good = [(two, head % ("2026.1", "2026,1,0,0"), disk(0x20261001)), (one + two, head % ("2026.2", "2026,2,0,0"), disk(0x20262001)),
            (one + two, head % ("2026.1.1", "2026,1,1,0"), disk(0x20261002)), (one + two, head % ("27.1.rc", "27,1,0,0"), disk(0x20271000)),
            (two.replace("2026.1", "27.1") + two, head % ("27.1", "27,1,0,0"), disk(0x20271001))]
    bad = [(one + two, head % ("2026.1", "2026,1,0,0"), None), (two, head % ("2026.2", "2026,2,0,0"), None),
           (one + two + two, head % ("2026.2", "2026,2,0,0"), None), (one + two, head % ("2026.2", "2026,1,0,0"), None),
           (one + two, head % ("2026.2", "2026,2,0,0"), disk(0x20261001)), (one, head % ("2026.2", "2026,2,0,0"), None),
           (one + two, head % ("27.1.rc", "27,1,0,0"), disk(0x20271001)), (two.replace("2026.1", "27.1") + two, head % ("27.1.1", "27,1,1,0"), None)]
    return sum(not faults(*g) for g in good) == len(good) and sum(len(faults(*b)) == 1 for b in bad) == len(bad)


def main():
    if len(sys.argv) > 2:
        raise SystemExit(__doc__)
    if not planted():
        raise SystemExit("serials: the check misses a planted fault")
    image = pathlib.Path(sys.argv[1]).read_bytes() if len(sys.argv) == 2 else None
    found = faults((HERE / "CHANGELOG.md").read_text(encoding="utf-8"), (HERE / "version.h").read_text(encoding="utf-8"), image)
    if found:
        raise SystemExit("serials: " + "; ".join(found))
    now = floppy.version.words()["VERSION"]
    print("serials: version %s has %08x, no released version has it%s" % (now, floppy.serial(now), "" if image is None else "; so has the floppy"))


if __name__ == "__main__":
    main()
