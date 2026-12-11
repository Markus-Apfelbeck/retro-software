"""Packs a built HP41CV.app into the published archive, the same bytes for the same app:
sorted names, owner root/wheel (0/0), one fixed mtime (18 Nov 2026, version 1.0.1), modes 755/644,
POSIX ustar, no compression; NeXT's gnutar and tar read it.

  python3 -I next/hp41cv/tools/mktar.py <folder that holds HP41CV.app> next/images/HP41CV-1.0.1.tar
"""
import io
import os
import sys
import tarfile

MTIME = 1794960000  # 2026-11-18 00:00:00 UTC
FILES = ["HP41CV.app/HP41CV", "HP41CV.app/HP41CV.tiff", "HP41CV.app/Resources/vectors41.txt"]


def info(name, kind, size=0, mode=0o644):
    t = tarfile.TarInfo(name)
    t.type, t.size, t.mode, t.mtime = kind, size, mode, MTIME
    t.uid = t.gid = 0
    t.uname, t.gname = "root", "wheel"
    return t


def main():
    src, out = sys.argv[1], sys.argv[2]
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w", format=tarfile.USTAR_FORMAT) as tar:
        for d in ["HP41CV.app/", "HP41CV.app/Resources/"]:
            tar.addfile(info(d, tarfile.DIRTYPE, mode=0o755))
        for f in FILES:
            data = open(os.path.join(src, f), "rb").read()
            mode = 0o755 if f == "HP41CV.app/HP41CV" else 0o644
            tar.addfile(info(f, tarfile.REGTYPE, len(data), mode), io.BytesIO(data))
    open(out, "wb").write(buf.getvalue())


if __name__ == "__main__":
    main()
