# Commodore 64

Programs for the Commodore 64 (PAL, 50 Hz), on a 1541 disk.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| Messiah: a Christmas suite (Handel's *Messiah* on one SID, with light; Georg, 2026) | `messiah/` | `images/messiah-suite-2026-11-25c.d64` | [Run it](messiah/README.md#run-it), [online](https://exhibit.nullo.de/exhibit/c64?software=c64.software.messiah-christmas-suite-2026&do=start&view=play) | [Build it](messiah/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh messiah/build.sh` rebuilds the disk from this repository and checks it byte for byte.
