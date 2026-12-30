"""cd.py OUTPUT NAME=FILE ...: an ISO 9660 CD image (level 1 names, one level of folders) with the files under the names given,
for example OPENGL/MGAGL.DLL=files/mgagl.dll. Text files (.TXT) get the line ends of Windows. The same files give the same image.
The fields are those of ECMA-119, the public form of ISO 9660."""
import struct
import sys

SECTOR = 2048
DATE = bytes((126, 12, 29, 0, 0, 0, 0))  # 29 December 2026
LONG_DATE = b"2026122900000000\0"
NO_DATE = b"0" * 16 + b"\0"


def both(n):
    return struct.pack("<I", n) + struct.pack(">I", n)


def both16(n):
    return struct.pack("<H", n) + struct.pack(">H", n)


def sectors(n):
    return (n + SECTOR - 1) // SECTOR


def record(name, at, size, folder):
    odd = b"" if len(name) % 2 else b"\0"
    body = b"\0" + both(at) + both(size) + DATE + bytes((2 if folder else 0, 0, 0)) + both16(1) + bytes((len(name),)) + name + odd
    return bytes((len(body) + 1,)) + body


def listing(me, parent, entries):
    out = record(b"\0", *me, True) + record(b"\1", *parent, True)
    for e in entries:
        r = record(*e)
        if len(out) % SECTOR + len(r) > SECTOR:
            out += bytes(-len(out) % SECTOR)
        out += r
    return out + bytes(-len(out) % SECTOR)


def table(folders, order):
    out = b""
    for name, at in folders:
        out += bytes((len(name), 0)) + struct.pack(order + "IH", at, 1) + name + (b"\0" if len(name) % 2 else b"")
    return out


def image(files, label):
    names = sorted({n.split("/")[0] for n in files if "/" in n})
    folder_at = {"": 20, **{n: 21 + i for i, n in enumerate(names)}}
    at = 21 + len(names)
    place = {}
    for n in sorted(files):
        place[n] = (at, len(files[n]))
        at += sectors(len(files[n]))
    root = (folder_at[""], SECTOR)
    blocks = {}
    for f in ("", *names):
        inside = [(n.rsplit("/", 1)[-1], n) for n in files if (n.split("/")[0] if "/" in n else "") == f]
        entries = [((s + ";1").encode(), *place[n], False) for s, n in inside]
        if not f:
            entries += [(n.encode(), folder_at[n], SECTOR, True) for n in names]
        blocks[folder_at[f]] = listing((folder_at[f], SECTOR), root, sorted(entries))
        assert len(blocks[folder_at[f]]) == SECTOR, "a folder of more than one sector"
    folders = [(b"\0", folder_at[""])] + [(n.encode(), folder_at[n]) for n in names]
    little, big = table(folders, "<"), table(folders, ">")

    def text(s, n):
        return s.encode().ljust(n)

    head = b"\1CD001\1\0" + text("", 32) + text(label, 32) + bytes(8) + both(at) + bytes(32)
    head += both16(1) + both16(1) + both16(SECTOR) + both(len(little)) + struct.pack("<II", 18, 0) + struct.pack(">II", 19, 0)
    head += record(b"\0", *root, True) + text("", 128 * 4) + text("", 37 * 3)
    head += LONG_DATE + LONG_DATE + NO_DATE + NO_DATE + b"\1\0"
    blocks[16] = head
    blocks[17] = b"\xffCD001\1"
    blocks[18], blocks[19] = little, big
    out = bytearray(at * SECTOR)
    for n, b in blocks.items():
        out[n * SECTOR:n * SECTOR + len(b)] = b
    for n, (where, size) in place.items():
        out[where * SECTOR:where * SECTOR + size] = files[n]
    return bytes(out)


def main():
    files = {}
    for word in sys.argv[2:]:
        name, path = word.split("=", 1)
        with open(path, "rb") as f:
            data = f.read()
        if name.endswith(".TXT"):
            data = data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
        files[name] = data
    with open(sys.argv[1], "wb") as f:
        f.write(image(files, "REACTOS_DRIVERS"))


if __name__ == "__main__":
    main()
