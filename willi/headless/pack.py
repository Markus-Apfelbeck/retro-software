#!/usr/bin/env python3
"""pack: the archive of a release: the three programs, the README, the licences and the sums, in one drawer.

  python3 headless/pack.py DIR OUT.zip      DIR: where headless/build.py put the programs

The same files give the same archive, byte for byte (fixed order and dates). Our own code, MIT licence.
"""
import hashlib
import os
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(HERE)
DRAWER = "Willi_UCI/"


def main(argv):
    if len(argv) != 3:
        raise SystemExit(__doc__)
    files = [(n, os.path.join(argv[1], n)) for n in ("Willi", "Willi_040", "Willi_000")]
    files += [("README.md", os.path.join(HERE, "README.md")), ("LICENSE", os.path.join(WILLI, "LICENSE")), ("NOTICE", os.path.join(WILLI, "NOTICE")),
              ("LICENSE-NETWORK", os.path.join(WILLI, "..", "networks", "LICENSE"))]
    data = []
    for name, path in files:
        with open(path, "rb") as f:
            data.append((name, f.read()))
    sums = "".join("%s  %s\n" % (hashlib.sha256(d).hexdigest(), n) for n, d in data)
    with zipfile.ZipFile(argv[2], "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name, d in data + [("SHA256SUMS", sums.encode())]:
            i = zipfile.ZipInfo(DRAWER + name, (2027, 1, 1, 12, 0, 0))
            i.compress_type, i.create_system, i.external_attr = zipfile.ZIP_DEFLATED, 3, 0o100755 << 16
            z.writestr(i, d, compresslevel=9)
    with open(argv[2], "rb") as f:
        print("%s  %s" % (hashlib.sha256(f.read()).hexdigest(), os.path.basename(argv[2])))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
