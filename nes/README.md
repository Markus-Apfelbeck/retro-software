# Nintendo Entertainment System (NES)

Programs for the NES and the Famicom (NTSC and PAL), on a cartridge. The chess program needs more work RAM than the
console has and is written for a cartridge with the MMC5 mapper and 64 KB of work RAM, as a flash cartridge with
MMC5 support provides.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess NES 2026.1 (engine LEO VI.3): the chess program of CalcSim Chess C64, played with the joypad | `calcsim-chess-nes/` | `images/calcsim-chess-nes-2026.1.nes` | [Run it](calcsim-chess-nes/README.md#run-it) | [Build it](calcsim-chess-nes/README.md#build-it) |
| MMC5 cartridge self-test 1, the test a cartridge passes before the chess program is trusted on it | `calcsim-chess-nes/` | `images/mmc5-selftest-1.nes` | [Run it, for testers](calcsim-chess-nes/README.md#run-it-for-testers) | [Build it](calcsim-chess-nes/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh calcsim-chess-nes/build.sh` rebuilds both images from this repository and checks it byte for byte;
`sh build.sh` runs every program of the machine. Tools: ACME 0.97 and Python 3.
