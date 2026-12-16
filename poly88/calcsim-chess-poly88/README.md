# CalcSim Chess Poly-88, MicroChess for the Poly-88, and CHESS51

Formerly: CHESS8080-2026 (now CalcSim Chess Poly-88) and CHESS8080 (now MicroChess for the Poly-88). Both were
published under those names on 8 December 2026. The tapes, the file and folder names below and the programs' own
screens keep them, since the published bytes do not change. CHESS51, the recovered transcription, is not the
project's work and keeps its name.

**CHESS51** (`;** CHESS **  VER 0.51  02/24/79`) is an unfinished 8080 transcription of Peter Jennings'
MicroChess, recovered in 2026 from a contributed Poly-88 cassette (tape 999, side A, 31 records, all with both
checksums holding). Its title reads "MicroChess (C) 1977. Written by: P. Jennings & T. O'Brien." It has the
shell, the board, the move entry and the MicroChess tables, but no move generator and no search: asked to move,
it answers "O-O" and moves nothing. The work of 2026 completed it twice:

| Program | Version | What it is | Runs at | Folder | Tape (`../images/`) | Tag |
|---|---|---|---|---|---|---|
| **CalcSim Chess Poly-88** (formerly CHESS8080-2026) | 2026.1, 8 Dec 2026 | the enhanced edition: the same face, a complete chess engine written in 2026 | 2000H-3FC1H, work area to 5FFFH (16K, 32K or 48K) | `chess8080-2026/` | `CHESS8080-2026.cas`, `CHESS8080-2026.wav` | `poly88-calcsim-chess-2026.1` |
| **MicroChess for the Poly-88** (formerly CHESS8080) | 2026.1, 8 Dec 2026 | the restored 1977 edition: the gaps filled as MicroChess does it, at the transcription's own addresses | 7000H-7E0FH (32K) | `chess8080/` | `CHESS8080.cas`, `CHESS8080.wav` | `poly88-microchess-2026.1` |
| **CHESS51** | as recovered | the transcription as recovered, byte for byte | 7000H (32K), through ASM G03 | `original/` | `CHESS51.cas` | none |

The article on the whole work, with the measurements and the showdown between the two editions:
`../docs/chess51-article.md`.

![CalcSim Chess Poly-88 at the start](media/CHESS8080-2026-start.png)

## Run it

**Needs:** a Poly-88 with Monitor 4.0 and its cassette interface:
32 KB for MicroChess and CHESS51, 16 KB for CalcSim Chess.

### CalcSim Chess Poly-88 (run it)

- **In the exhibit:** [Run
  online](https://exhibit.nullo.de/exhibit/poly88?software=poly88.software.chess8080-2026&do=start), or the
  Library's entry for this program (formerly *CHESS8080-2026*) and *Run*: a 16K Poly-88, the tape in the deck,
  `PCH2026` typed at the Monitor. By hand: Machine Settings, memory 16 KB (or more); insert `CHESS8080-2026.cas`
  into the cassette deck; at the Monitor type `PCH2026` RETURN (no space between P and the name).
- **On the real machine:** play `CHESS8080-2026.wav` (Polyphase, 2400 baud; the program file `CH2026` only) into
  the cassette interface and type `PCH2026` RETURN at the Monitor. The program loads at 2000H and starts by itself.
  The full tape (program, then its source `S2026` for ASM G03) is `CHESS8080-2026.cas`.
- **What it shows:** the MicroChess title and "Do you want WHITE ? (Y,N)", then the board with its row digits,
  ranks and files and the prompt `CMD:`. Moves in MicroChess squares (`64-44` RETURN; `64-44M` moves without an
  answer) or in algebraic form (`e2e4`, `e7e8q`); `O-O` and `O-O-O` castle. G: the computer moves. D: board.
  E: change sides. S: level (S 5 s, B 15 s, N 45 s a move). R: resign. A/N: board after each move on or off.
  B: take back a move. F `<fen>`: set up a position. P `<n>`: count the move tree (perft). H: help.

### MicroChess for the Poly-88 (run it)

- **In the exhibit:** [Run
  online](https://exhibit.nullo.de/exhibit/poly88?software=poly88.software.chess8080&do=start), or the Library's
  entry for this program (formerly *CHESS8080*) and *Run*: a 32K Poly-88, `PCH8080` at the Monitor. By hand: memory
  32 KB; insert `CHESS8080.cas`; type `PCH8080` RETURN.
- **On the real machine:** play `CHESS8080.wav` (Polyphase; the program file `CH8080` only) and type `PCH8080`
  RETURN at the Monitor. The program loads at 7000H and starts by itself.
- **What it shows:** as CalcSim Chess Poly-88, with MicroChess' own commands (G D E S R A N and moves in squares); it
  thinks 40 to 180 seconds a move at every level. It never castles except from its book, does not capture en
  passant or promote, and does not check the player's moves: the weaknesses of the 1977 algorithm, kept on purpose
  (`chess8080/CHANGES.txt`).
- **Assembling it on the Poly-88 with ASM G03** (the period assembler; its tape is in the exhibit's Library): ASM
  G03's symbol table holds 128 entries (the byte at 2006H = 80H), the program has 217. After loading ASM G03, at its
  `*`: `MNTR` (front panel); `L2006` RETURN (shows `80`); `FE` RETURN; `SP`, `J2000` RETURN, `G` (ASM G03 restarts
  with 254 entries); `LOADP /S8080/` (the source from `CHESS8080.cas`); `ASMB 7000 9000` ("No assembly errors").
  Then `MNTR` and a copy routine keyed in at 0C80H, each byte as `L0C8x` RETURN and the value RETURN:
  `21 00 90 11 00 70 01 10 0E 7E 12 23 13 0B 78 B1 C2 89 0C C3 00 70`; `SP`, `J0C80` RETURN, `G`. The object made
  this way is byte for byte `chess8080/CHESS8080.BIN`. Reloading ASM G03 undoes the change.

### CHESS51 (run it)

- **In the exhibit:** the Library's *CHESS51* holds the recovered tape ([open
  it](https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.chess51)); load ASM G03 from the Library,
  insert the CHESS51 tape and continue as below.
- **On the real machine or by hand:** CHESS51 is a source text for ASM G03. Load ASM G03, insert `CHESS51.cas`,
  then `LOADP /CHESS51/`, `ASMB 7000`, `CALL 7000`. It shows the title, "Do you want WHITE ?", the board and `CMD:`;
  asked to move it answers "O-O" and moves nothing, as found.
- `CHESS51.cas` is rebuilt from `original/CHESS51.ASM` by the tape writer: its records hold the recovered text
  byte for byte; only the undefined data byte of its end and auto-execute records differs from the recording.

## Build it

**Tools (pinned, in this repository):** Python 3 (standard library only); `tools/asm88/asm88.py`, a host
assembler for the Poly-88 assembler's source dialect whose output equals ASM G03's on CHESS51 and on MicroChess for
the Poly-88;
`tools/p88tape/mktape.py` (POLYFORMAT tape images); for the WAVs Node.js 22.18 or newer, which runs
`shared/poly88-tape/cas2wav.ts` as it is. Nothing is installed.

**One command** (from the repository's root): `sh poly88/build.sh` (or `sh
poly88/calcsim-chess-poly88/build.sh` for the chess programs alone). The chain:

1. `original/CHESS51.ASM` → `tools/mkrestored.py` → `chess8080/CHESS8080.ASM` (every replacement is listed in the
   script and in `chess8080/CHANGES.txt`);
2. `CHESS8080.ASM` → `asm88.py` at 7000H → `chess8080/CHESS8080.BIN` (3,600 bytes, 217 symbols);
3. `chess8080-2026/src/part1-3.asm` with the piece-square tables of `tools/mkpst.py` →
   `chess8080-2026/CHESS8080-2026.ASM` → `asm88.py` at 2000H → `CHESS8080-2026.BIN` (8,130 bytes, 531 symbols);
4. the tapes: the program as absolute records with an auto-execute record, then the source as text records
   (`CH8080` + `S8080`, `CH2026` + `S2026`), and CHESS51 alone; the program files as Polyphase WAVs.

| Product | SHA-256 |
|---|---|
| `chess8080/CHESS8080.BIN` | `eeabcc24f5baf05670fa359083928c4cb744ac18f4fe24d5b09b2c91571dd06a` |
| `chess8080-2026/CHESS8080-2026.BIN` | `0ab397733e59fd24c4533b16663df2731f5d01312a4e420b2f214c3c309fa763` |
| `../images/CHESS8080.cas` | `8380744a41e7ff96024428ca8a811122428b632886d016405b0fb2b28c05d358` |
| `../images/CHESS8080-2026.cas` | `683c1acf6db554aa3970269465decbb2d6359a6e24fe977709d1411c4d476b25` |
| `../images/CHESS51.cas` | `a4673ffcc5447c40f135b330c35ea10e511f14e8646bef1470e34aa327f2e4be` |
| `../images/CHESS8080.wav` | `0731f2ee2a5f52807f6420bbff33d86b1c4d231f66c919f90dcf6e5fcd5ce054` |
| `../images/CHESS8080-2026.wav` | `02ae9b4d987175123bd00d15a7f246943ee4dda4a295656fb30d2531bc285e1b` |

**Verify:** `build.sh` compares every intermediate and product with the committed file (`cmp`); `sh
poly88/build.sh` also checks `../images/SHA256SUMS`. The two `.cas` tapes of the editions are byte for byte the
library packs' tapes. The WAVs were read back with the project's Poly-88 tape decoder: 16 of 16 and 33 of 33
records with both checksums holding.

**Linux, macOS, Windows:** Python and Node run the same on all three; `build.sh` needs a POSIX shell with `cmp`
(Windows: Git Bash or WSL). Without Node, steps 1-4 up to the `.cas` tapes need Python alone.

## Measured

- MicroChess for the Poly-88: its move generator agrees with every count of a reference under MicroChess' own rules
  (`chess8080/perft-microchess-rules.txt`).
- CalcSim Chess Poly-88: perft to depth 4 on the six standard test positions, 24 of 24 counts equal to the published
  ones (`chess8080-2026/perft.txt`); about 110 positions a second at 1.8432 MHz.
- Ten test positions (`showdown/test-positions.txt`): CalcSim Chess 10 of 10, MicroChess 9 of 10.
- Twelve games, MicroChess at Normal (`showdown/head-to-head/`): CalcSim Chess at 45 s, 15 s and 5 s a move won 4 of
  4, 4 of 4 and 2 of 4; the other two were drawn by repetition.
- The showdown on two Poly-88s, CalcSim Chess white at 45 s: 1-0 after 22.Qxc8# (`showdown/showdown.pgn`, the
  think times in `showdown/showdown-timing.csv`; the video `media/SHOWDOWN.mp4`).
- The match against CalcSim Chess IBM 5100 PALM on an IBM 5100, CalcSim Chess Poly-88 at 45 s: 6-4 over ten games,
  three wins, one loss, six draws (`../../ibm5100/docs/media/chess5100-match.pgn`; see `../../ibm5100/README.md`).

## Licence

All three programs are derivations of MicroChess (MicroChess © 1976 Peter Jennings, benlo.com, used with
permission). Peter Jennings' "History of Microchess"
(https://www.benlo.com/microchess/index.html) states: "Derivations from the original code are now open source and
subject to the MIT license and should contain the reference Copyright 1976 Peter Jennings benlo.com and the MIT
License text." `LICENSE` holds that reference and the MIT License text; both programs of 2026 carry both in
their header comments, and the additions of 2026 carry the same licence. `original/CHESS51.ASM` is kept byte for
byte as recovered, so its notice is `LICENSE` beside it. The screenshots, the videos, the logs and the article are
the project's (CC BY 4.0; the measurement logs CC0).

## Provenance

`PROVENANCE`.
