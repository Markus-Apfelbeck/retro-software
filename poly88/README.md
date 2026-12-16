# PolyMorphic Poly-88 and System 8813

The PolyMorphic Systems Poly-88 (1976): an Intel 8080 at 1.8432 MHz on the S-100 bus, the Video Terminal Interface
(64 x 16 characters with 2 x 3 graphics cells, at F800H), Monitor 4.0 in ROM, and a cassette interface for
Polyphase (2400 baud) and Byte Standard (300 baud) tapes. The System 8813 is the same machine with minifloppy
drives and the Exec disk operating system. The programs here load from cassette at the Monitor (`P` and the file's
name), and some also from an Exec disk; two drive add-on cards: PAiA's 8780 Equally Tempered D/A (music, port FFH)
and PAiA's SS-100 with the Votrax SC-01 (speech, ports 30H/31H).

## Programs

| Program | What it does | Images (`images/`) | Run it | Build it |
|---|---|---|---|---|
| Poly-88 Sings Christmas Carols | six carols on PAiA's 8780, Handel's "For unto us" among them | `christmas-player-1.1.1.cas`, `.wav`, `.dsk` | [Run it](poly-88-sings-christmas-carols/README.md#run-it) | [Build it](poly-88-sings-christmas-carols/README.md#build-it) |
| Poly-88 Speaks | English to speech on PAiA's SS-100, two voices (1976 and 2026) | `poly-speaks-1.2.0.cas`, `.wav`, `.dsk` | [Run it](poly-88-speaks/README.md#run-it) | [Build it](poly-88-speaks/README.md#build-it) |
| CalcSim Chess Poly-88 2026.1 (formerly CHESS8080-2026) | CHESS51 completed with a 2026 chess engine | `CHESS8080-2026.cas`, `.wav` | [Run it](calcsim-chess-poly88/README.md#calcsim-chess-poly-88-run-it) | [Build it](calcsim-chess-poly88/README.md#build-it) |
| MicroChess for the Poly-88 2026.1 (formerly CHESS8080) | CHESS51 restored after the 1977 MicroChess algorithm | `CHESS8080.cas`, `.wav` | [Run it](calcsim-chess-poly88/README.md#microchess-for-the-poly-88-run-it) | [Build it](calcsim-chess-poly88/README.md#build-it) |
| CHESS51 | the 1979 MicroChess transcription as recovered (a source for ASM G03) | `CHESS51.cas` | [Run it](calcsim-chess-poly88/README.md#chess51-run-it) | [Build it](calcsim-chess-poly88/README.md#build-it) |
| FPBENCH 1.0 | a floating-point benchmark for PolyMorphic BASIC (C04 with and without the FPB-A, A00, 8V27) | the listings in `fpbench/` | [Run it](fpbench/README.md#run-it) | [Build it](fpbench/README.md#build-it) |

Every program runs in the browser on the public Poly-88 exhibit at exhibit.nullo.de: each *Run it* section has a
link that opens the exhibit with the program loaded and started.

## Images

`images/` holds the ready-to-run media, their SHA-256 in `images/SHA256SUMS`:

- `.cas`: the tape's POLYFORMAT records one after another (sync characters, SOH, header, data, checksums), the
  form the project's library and the deramp.com Poly-88 images use;
- `.wav`: the same records (for the chess editions, the program file) in Polyphase, 2400 baud, 44.1 kHz 16-bit
  mono, to play into a real cassette interface or record onto a cassette;
- `.dsk`: an Exec disk for the System 8813, 89,600 bytes (35 tracks of 10 sectors of 256 bytes, track by track).

`sh build.sh` builds every program from this repository and checks every image byte for byte (Node.js 22.18 or newer and
Python 3; nothing to install: the assembler is in `../tools/asm80`).

## Documents

- `docs/chess51-article.md`: MicroChess on the Poly-88: the unfinished 1979 port, restored as in 1977 (MicroChess
  for the Poly-88), and completed with 2026 techniques (CalcSim Chess Poly-88); the ASM G03 symbol-table finding; the measurements and the showdown.
- `docs/poly88-cassettes.md`: how Poly-88 cassettes are read, restored and written: the two recording methods,
  POLYFORMAT, what real tapes taught, how the tapes here are made.
- `docs/poly-88-speaks-voice.md`: Poly-88 Speaks from the 1976 rules to the 2026 voice, iteration by iteration,
  with the measurements.

## Licence

The programs are MIT; the documents CC BY 4.0. Each program's README names what it carries under another licence:
the note events of Handel's chorus (after Nicolas Sceaux's edition, CC BY-SA 4.0) in Poly-88 Sings Christmas Carols;
the NRL letter-to-sound rules (the Unlicense) and the New General Service List (CC BY-SA 4.0) in Poly-88 Speaks; the
MicroChess notice (Copyright 1976 Peter Jennings benlo.com, MIT; used with permission) for the three chess programs
(`calcsim-chess-poly88/NOTICE`).
No ROM and no PolyMorphic software is in this repository: the programs run on the machine's own Monitor, Exec and
BASIC.
