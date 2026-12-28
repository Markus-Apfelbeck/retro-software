# MSX

Programs for the MSX2, the MSX2+ and the turbo R.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| The Messiah suite for the MSX2+ (YM2413, PSG, V9958; Georg the Younger, 2026), on C-BIOS | `messiah/` | `images/messiah-msx2p.rom` (256 KB ASCII16 MegaROM) | [Run it](messiah/README.md#run-it) | [Build it](messiah/README.md#build-it) |
| CSTERM, the Shift-JIS terminal for the turbo R (ANSI-BBS, VT100, XMODEM, ZMODEM over the RS-232C cartridge; 2026) | `csterm/` | `images/CSTMGNP.ROM` (128 KB ASCII16 MegaROM), `images/CSTERMNP.ROM` (32 KB); both without the PETSCII mode | [Run it](csterm/README.md#run-it) | [Build it](csterm/README.md#build-it) |
| CalcSim Chess MSX 2026.9 and 2027 RC1, a release candidate: a chess program for the MSX2 and the turbo R (Z80 and R800; engine Xaver V with a neural network from 128 KB on, in 2027 RC1 named Xaver V NNUE 32, Xaver IV without a network with 64 KB; levels by average time), derived from MicroChess | `calcsim-chess-msx/` | `images/calcsim-chess-msx-2027-rc1.dsk`, `calcsim-chess-msx-2027-rc1.rom`, `calcsim-chess-msx-2027-rc1/CHESS.BIN`; of 2026.9 `calcsim-chess-msx-2026.9.dsk` (720 KB disk), `calcsim-chess-msx-2026.9.rom` (256 KB ASCII8 cartridge; from loaders such as SofaROM it runs without the network), `calcsim-chess-msx-2026.9/CHESS.BIN` (one file to BLOAD); the earlier releases and revisions beside them (2026.8 the last with Xaver IV alone, 2026.7 revision 2 the last with Xaver III.1, 2026.7's first media among them; 2026.6 revision 2 the last with a fixed limit a move, 2026.5 the last with Xaver III, 2026.4 revision 2 the last with Xaver II, 2026.3 revision 5 the last with Xaver 1) | [Run it](calcsim-chess-msx/README.md#run-it) | [Build it](calcsim-chess-msx/README.md#build-it) |
| turbo R English translation: the project's English translation of the FS-A1ST and FS-A1GT system ROMs, as a byte patch against the Japanese ROMs (in progress; the folder is reserved) | `turbor-english-translation/` | none: a patch, applied to the user's own ROMs (`roms/`) | | [Build it](turbor-english-translation/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). Each program's
`build.sh` rebuilds its image from this repository and checks it byte for byte; `sh build.sh` here runs all three.
