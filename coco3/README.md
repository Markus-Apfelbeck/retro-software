# Tandy Color Computer 3

Programs for the Color Computer 3 of 1986 with 128 KB or more. A Color Computer 3 as sold has a 68B09E; the Hitachi
HD6309 is an upgrade chip that some owners have put in its place.

| Program | Folder | Images | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess CoCo 2026.2 (engine Franz I): a chess program with a board in 16 colours | `calcsim-chess-coco/` | `images/calcsim-chess-coco-2026.2.dsk`, `-68b09e.rom`, `-hd6309.rom` | [Run it](calcsim-chess-coco/README.md#run-it) | [Build it](calcsim-chess-coco/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). `sh build.sh` rebuilds those of
2026.2 from this repository and checks them byte for byte; those of 2026.1 are kept as released. The build needs Python 3 and nothing else.
