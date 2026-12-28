# NeXT

Programs for the NeXT computers under OPENSTEP 4.2.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| Messiah.app (Handel's *Messiah* on the DSP56001 with light on the NeXTdimension; Georg, 2026), work in progress | `messiah/` | none yet: held back until the guest build is shown to be reproducible (README) | [Run it](messiah/README.md#run-it) | [Build it](messiah/README.md#build-it) |
| CalcSim Chess NeXT 2026.3 (a chess program with two boards, clocks and the move list, engine Willi III.3; 2026) | `calcsim-chess-next/` | none: it is built inside OPENSTEP | [Build it](calcsim-chess-next/README.md#build-it) | [Build it](calcsim-chess-next/README.md#build-it) |
| HP41CV.app (an HP-41CV, Hewlett-Packard's calculator of 1980, with printer, card reader and modules; 2026, version 1.0.2); the prebuilt bundle carries HP's ROM images and runs out of the box, a build from the sources needs the user's own | `hp41cv/` | `images/HP41CV-1.0.2.tar` (the app bundle, m68k, with the HP-41CV ROM images, Hewlett-Packard's copyright; sha256 in `images/SHA256SUMS`) | [Run it](hp41cv/README.md#run-it), [Install it](hp41cv/README.md#install-it) | [Build it](hp41cv/README.md#build-it) |

NeXT programs are built inside OPENSTEP with its own Developer tools, which are not free software. What can be
checked without them is checked on the host:
- `sh messiah/gen.sh` makes the generated sources and compares them with `messiah/GENERATED.sha256`, byte for byte;
- `sh calcsim-chess-next/check.sh` compares the pictures of CalcSim Chess NeXT with their checksums and tests its move notation, and
  the engine too when that has been fetched;
- `sh hp41cv/check.sh` draws HP41CV.app's icon again, builds its core as strict C89, checks the bundle and every
  file in it, and runs its test vectors on the bundle's ROM images.
