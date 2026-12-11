"""Packs a built HP41CV.app and the HP-41CV ROM images into the published archive, the same bytes for the
same inputs: sorted names, owner root/wheel (0/0), one fixed mtime (11 Dec 2026, version 1.0.2), modes 755/644,
POSIX ustar, no compression; NeXT's gnutar and tar read it.

The ROM images go to HP41CV.app/Resources/ROMs, the last folder the app searches (ROMs/README.md), so the
unpacked app runs without an installation. They are not part of the source tree: the second argument names a
folder that holds the six module files of ROMs/README.md, each checked against GENERATED.sha256.

  python3 -I next/hp41cv/tools/mktar.py <folder that holds HP41CV.app> <ROM folder> next/images/HP41CV-1.0.2.tar
"""
import hashlib
import io
import os
import sys
import tarfile

MTIME = 1796947200  # 2026-12-11 00:00:00 UTC
APP = ["HP41CV.app/HP41CV", "HP41CV.app/HP41CV.tiff", "HP41CV.app/Resources/vectors41.txt"]
ROMS = ["CARD-RDR.MOD", "MATH.MOD", "NUT-CV.MOD", "PRINTER.MOD", "STAT.MOD", "TIME.MOD"]
SUMS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "GENERATED.sha256")


def info(name, kind, size=0, mode=0o644):
    t = tarfile.TarInfo(name)
    t.type, t.size, t.mode, t.mtime = kind, size, mode, MTIME
    t.uid = t.gid = 0
    t.uname, t.gname = "root", "wheel"
    return t


def main():
    src, roms, out = sys.argv[1], sys.argv[2], sys.argv[3]
    pinned = dict(line.split()[::-1] for line in open(SUMS) if line.strip())
    members = [(f, os.path.join(src, f)) for f in APP]
    members += [("HP41CV.app/Resources/ROMs/" + r, os.path.join(roms, r)) for r in ROMS]
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w", format=tarfile.USTAR_FORMAT) as tar:
        for d in ["HP41CV.app/", "HP41CV.app/Resources/", "HP41CV.app/Resources/ROMs/"]:
            tar.addfile(info(d, tarfile.DIRTYPE, mode=0o755))
        for name, path in sorted(members):
            data = open(path, "rb").read()
            if hashlib.sha256(data).hexdigest() != pinned.get(name):
                raise SystemExit(f"mktar: {path} does not match {name} in GENERATED.sha256")
            mode = 0o755 if name == "HP41CV.app/HP41CV" else 0o644
            tar.addfile(info(name, tarfile.REGTYPE, len(data), mode), io.BytesIO(data))
    open(out, "wb").write(buf.getvalue())


if __name__ == "__main__":
    main()
