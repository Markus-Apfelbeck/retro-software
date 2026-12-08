# MSX

Programs for the MSX2+ and the turbo R.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| The Messiah suite for the MSX2+ (YM2413, PSG, V9958; Georg the Younger, 2026), on C-BIOS | `messiah/` | `images/messiah-msx2p.rom` (256 KB ASCII16 MegaROM) | [Run it](messiah/README.md#run-it) | [Build it](messiah/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). Each program's
`build.sh` rebuilds its image from this repository and checks it byte for byte.
