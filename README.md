# retro-software

Original software and tools for historic computers, written by the CalcSim project: chess programs, music,
speech, terminals, benchmarks and a calculator for machines from the Datapoint 2200 of 1970 to the NeXT under
OPENSTEP 4.2, and the reconstructions of historic software that the project's research produced. Every program comes
with its sources, a build that reproduces its published image byte for byte, and a ready-to-run image for the real
machine and for the project's emulators.

The programs run on the real hardware, or on the documented machine with a documented replica part (see
*Reconstructions, analyses and third-party material*). Most of them can also be started in the browser on the
public exhibits at exhibit.nullo.de; each program's *Run it* section has the link.

## Machines and programs

| Program | Machine | What it is | Language / CPU | Licence | Build |
|---|---|---|---|---|---|
| [Altair programs](altair/altair-programs/README.md) | [MITS Altair 8800](altair/README.md) | five Teletype programs (the carols on PAiA's 8780, a Christmas card, generative compositions, the front panel in overstrikes, a paper-tape banner) and the 39-byte tape bootstrap | 8080 assembly (ASM80) | MIT; the carol's note events CC BY-SA 4.0 | `sh altair/build.sh` |
| [Altair Speaks](altair/altair-speaks/README.md) | MITS Altair 8800 | English to speech on PAiA's SS-100 (Votrax SC-01), with the engine of Poly-88 Speaks | 8080 assembly (ASM80) | MIT; rules Unlicense, word list CC BY-SA 4.0 | `sh altair/build.sh` |
| [Poly-88 Sings Christmas Carols](poly88/poly-88-sings-christmas-carols/README.md) | [PolyMorphic Poly-88, System 8813](poly88/README.md) | six carols on PAiA's 8780 D/A, on cassette and Exec disk | 8080 assembly (ASM80) | MIT; the chorus's note events CC BY-SA 4.0 | `sh poly88/build.sh` |
| [Poly-88 Speaks](poly88/poly-88-speaks/README.md) | PolyMorphic Poly-88 | English to speech on PAiA's SS-100, a 1976 and a 2026 voice | 8080 assembly (ASM80) | MIT; rules Unlicense, word list CC BY-SA 4.0 | `sh poly88/build.sh` |
| [CalcSim Chess Poly-88 2026.1, MicroChess for the Poly-88 2026.1, CHESS51](poly88/calcsim-chess-poly88/README.md) | PolyMorphic Poly-88 | a chess program with a 2026 engine, the 1977 MicroChess algorithm restored, and the unfinished 1979 MicroChess transcription they complete, as recovered from tape | 8080 assembly (PolyMorphic's dialect, `tools/asm88`) | MIT (MicroChess notice) | `sh poly88/calcsim-chess-poly88/build.sh` |
| [FPBENCH 1.0](poly88/fpbench/README.md) | PolyMorphic Poly-88, System 8813 | a floating-point benchmark for three PolyMorphic BASICs | PolyMorphic BASIC | MIT | listings; `sh poly88/build.sh` checks them |
| [T100 Sings Christmas Carols](t100/t100-sings-christmas-carols/README.md) | [Toshiba T100, Pasopia PA7010](t100/README.md) | six carols on the machine's one square-wave voice, a self-starting disk | Z80 assembly (ASM80) | MIT; the chorus's note events CC BY-SA 4.0 | `sh t100/build.sh` |
| [The Machine and Its Story](t100/the-machine-and-its-story/README.md) | Toshiba T100, Pasopia PA7010 | the T100 Tour: the machines' history in six chapters, English and Japanese | Z80 assembly (ASM80) | MIT; font k8x12 under its own free licence | `sh t100/build.sh` |
| [CalcSim Chess IBM 5100 2026.2, BASIC](ibm5100/calcsim-chess-ibm5100/basic/README.md) | [IBM 5100](ibm5100/README.md) | legal chess with alpha-beta at three levels, and a test build with perft | IBM 5100 BASIC | MIT | `sh ibm5100/build.sh` |
| [CalcSim Chess IBM 5100 2026.2, PALM](ibm5100/calcsim-chess-ibm5100/palm/README.md) | IBM 5100 | the BASIC edition's engine in machine code, started through IBM's DCP1 | PALM machine code | MIT | `sh ibm5100/build.sh` |
| [CalcSim Chess IBM 5100 2026.2, APL](ibm5100/calcsim-chess-ibm5100/apl/README.md) | IBM 5100 | a small chess as array programming | IBM 5100 APL | MIT | `sh ibm5100/build.sh` |
| [8008 Basic](micral-n/8008-basic/README.md) | [R2E Micral N](micral-n/README.md) | a reconstruction of the 1974 Illinois BASIC for the 8008, of which no code survives, with Datapoint's floating-point package | 8008 assembly (`tools/asm8008`) | MIT; the floating-point package © Datapoint (`NOTICE`) | `sh micral-n/8008-basic/build.sh` |
| [SCELBAL](micral-n/scelbal/README.md) | R2E Micral N | Scelbi's BASIC of 1976–77 with its two supplements, transcribed from the printed listings | 8008 assembly (`tools/asm8008`) | © Scelbi, not MIT (`NOTICE`); the project's glue MIT | `sh micral-n/scelbal/build.sh` |
| [CalcSim Chess Micral N 2026.1, MicroChess for the Micral N 2026.1](micral-n/calcsim-chess-micraln/README.md) | R2E Micral N | the Datapoint 2200 programs translated to the 8008: a complete chess engine and the 1976 MicroChess algorithm | 8008 assembly (the 2200 assembler with its 8008 target, cross-checked by `tools/asm8008`) | MIT (MicroChess notice) | `sh micral-n/build.sh` |
| [CalcSim Chess Datapoint 2200 2026.1, MicroChess for the Datapoint 2200 2026.1](datapoint2200/calcsim-chess-datapoint2200/README.md) | [Datapoint 2200](datapoint2200/README.md) | the Poly-88 programs translated to the 2200, on self-loading cassettes | Datapoint 2200 assembly (`tools/dp2200asm`) | MIT (MicroChess notice) | `sh datapoint2200/calcsim-chess-datapoint2200/build.sh` |
| [Datapoint FP package analysis](datapoint2200/fp-package-analysis/README.md) | Datapoint 2200 | Datapoint's floating-point package of 1971–72, recovered and annotated, with its 8008 port | Datapoint 2200 and 8008 assembly | © Datapoint; annotations CC BY 4.0 (`NOTICE`) | `sh datapoint2200/fp-package-analysis/verify.sh` |
| [Messiah suite (MSX2+)](msx/messiah/README.md) | [MSX2+](msx/README.md) | Handel's *Messiah* on the YM2413 and the PSG, with light on the V9958; a MegaROM cartridge that runs on C-BIOS | Z80 assembly (ASM80), Python | MIT; score data CC BY-SA 4.0 (`NOTICE`) | `sh msx/messiah/build.sh` |
| [CSTERM](msx/csterm/README.md) | MSX turbo R | a Shift-JIS terminal: ANSI-BBS, VT100, XMODEM and ZMODEM over the RS-232C cartridge | Z80 assembly (the project's assembler, Rust) | MIT | `sh msx/csterm/build.sh` |
| [CalcSim Chess MSX 2026.10](msx/calcsim-chess-msx/README.md) | MSX2, MSX turbo R | a chess program whose one engine runs on the Z80 and the R800 (Xaver V NNUE 32, with a small neural network, from 128 KB on; Xaver IV without a network with 64 KB), derived from MicroChess | Z80 / R800 assembly (sjasmplus) | MIT (MicroChess notice) | `sh msx/calcsim-chess-msx/build.sh` |
| [CalcSim Chess ZX Spectrum 2026.5 and 2027 RC4 (48K), 2026.6 and 2027 RC1 (128K)](zx/calcsim-chess-zx/README.md) | [Sinclair ZX Spectrum 48K, 128K](zx/README.md) | a chess program with the engine of CalcSim Chess MSX (Xaver IV; in 2027 RC4, a release candidate, Xaver V NNUE 16; on the 128K Xaver V NN32 and, in 2027 RC1, a release candidate, Xaver V NNUE 32, each with a small neural network) and the keys of Quirkafleeg 48K; a tape for each machine | Z80 assembly (sjasmplus) | MIT (MicroChess notice) | `sh zx/calcsim-chess-zx/build.sh` |
| [CalcSim Chess Jupiter Ace 2027 alpha 3](ace/calcsim-chess-ace/README.md) | [Jupiter Ace](ace/README.md) | a test version of a chess program for the Ace with a 48K memory pack, started from Forth, with the engine of the ZX Spectrum 48K's 2027 RC3 (Xaver V NNUE 16, with a small neural network); a cassette (checked in emulation only) | Z80 assembly (sjasmplus) | MIT (MicroChess notice) | `sh ace/calcsim-chess-ace/build.sh` |
| [CalcSim Chess CPC 2026.1 alpha 3](cpc/calcsim-chess-cpc/README.md) | [Amstrad and Schneider CPC 6128](cpc/README.md) | a test version of a chess program with the engine of CalcSim Chess MSX (Xaver V NN32, with a small neural network); arrows or joystick, German and English, a disk and four expansion ROMs (checked in emulation only) | Z80 assembly (sjasmplus) | MIT (MicroChess notice) | `sh cpc/calcsim-chess-cpc/build.sh` |
| [CalcSim Chess T100 2026.3](t100/calcsim-chess-t100/README.md) | [Toshiba T100, Pasopia PA7010](t100/README.md) | a chess program with the engine Xaver III.2 (no neural network), a board in eight colours, games on its own disk; one disk for both machines | Z80 assembly (sjasmplus) | MIT (MicroChess notice) | `sh t100/calcsim-chess-t100/build.sh` |
| [turbo R English translation](msx/turbor-english-translation/README.md) | MSX turbo R (FS-A1ST, FS-A1GT) | the project's English translation of the system ROMs, as a byte patch; in progress | patch | MIT | `sh msx/turbor-english-translation/build.sh` (needs the user's ROMs) |
| [Messiah: a Christmas suite](c64/messiah/README.md) | [Commodore 64](c64/README.md) | Handel's *Messiah* on one SID, with light; a 1541 disk | 6510 assembly (ACME), Python | MIT; score data CC BY-SA 4.0 (`NOTICE`) | `sh c64/messiah/build.sh` |
| [CalcSim Chess C64 2026.9 to 2026.11, bot form 2026.9.1](c64/calcsim-chess-c64/README.md) | Commodore 64 | a chess program for the stock C64 with a 1541, derived from MicroChess; the match form with engine LEO VIII.1 NN8 and its neural network, in 2026.10 LEO VIII.2 and in 2026.11 LEO VIII.3 (disk, tape, PRG), the exhibit's play disk and PRG (LEO VII.2) and the bot form (LEO VIII.1 NN8 in 2026.9.1, LEO VIII NN8 in 2026.8.1, LEO VII.5 in 2026.7) | 6510 assembly (ACME), Python | MIT (MicroChess notice); the network of 2026.10 and 2026.11 CC BY 4.0 | `sh c64/calcsim-chess-c64/build.sh` |
| [CalcSim Chess C128 2026.3](c128/calcsim-chess-c128/README.md) | [Commodore 128](c128/README.md) | chess on the 80-column screen with the 8502 at 2 MHz throughout, engine LEO VIII NN8 with a small neural network and a 4,096-entry table in the second 64 KB bank; a disk that boots itself (checked in emulation only) | 6502 assembly (ACME), Python | MIT (MicroChess notice) | `sh c128/build.sh` |
| [CalcSim Chess VC 20 2026.1](vc20/calcsim-chess-vc20/README.md) | [Commodore VC 20 (VIC-20)](vc20/README.md) | the chess program of the C64, engine LEO VII, node for node, for the VC 20 with 32 KB of expansion, PAL or NTSC; a disk, a tape and the PRG (checked in emulation only) | 6502 assembly (ACME), Python | MIT (MicroChess notice) | `sh vc20/build.sh` |
| [CalcSim Chess PET 2026.1](pet/calcsim-chess-pet/README.md) | [Commodore PET 4032, 8032](pet/README.md) | the chess program of the C64, engine LEO VII with a quarter of its table, for the PET with BASIC 4 and 32 KB, 40 or 80 columns; a disk, a tape and the PRG (checked in emulation only) | 6502 assembly (ACME), Python | MIT (MicroChess notice) | `sh pet/build.sh` |
| [MicroChess for the PET 2026.1](pet/microchess-pet/README.md) | Commodore PET 2001, 4032, 8032 | Peter Jennings' MicroChess of 1976 for the KIM-1, byte for byte at its own addresses, with the PET's screen and keyboard in place of the KIM-1's display and keypad; compared with the original move for move (in emulation only) | 6502 machine code of 1976, 6502 assembly (ACME) | MIT (MicroChess © 1976 Peter Jennings, used with permission) | `sh pet/build.sh` |
| [CalcSim Chess NES 2026.1](nes/calcsim-chess-nes/README.md) | [Nintendo Entertainment System](nes/README.md) | the chess program of the C64, release 2026.1 with the engine LEO VII (released as "the core of LEO VI.3"), for an MMC5 cartridge with 64 KB of work RAM, and the cartridge's self-test (both checked in emulation only; reports from real cartridges welcome) | 6502 assembly (ACME), Python | MIT (MicroChess notice) | `sh nes/build.sh` |
| [CalcSim Chess CoCo 2026.2](coco3/calcsim-chess-coco/README.md) | [Tandy Color Computer 3](coco3/README.md) | a chess program with a board in 16 colours, engine Franz I, in a form for the 68B09E of the machine as sold and one for the HD6309, an upgrade chip; a disk for both, on which games are saved, and two cartridge files (checked in emulation only) | 6809 and HD6309 assembly (`tools/asm6309`), Python | MIT (MicroChess notice) | `sh coco3/build.sh` |
| [CalcSim Chess PC-1500 2026.1](pc1500/calcsim-chess-pc1500/README.md) | [Sharp PC-1500A with the CE-161](pc1500/README.md) | the engine of CalcSim Chess C64 in its reduced form LEO pocket, node for node, on the pocket computer's line of 26 characters, the board printed on the CE-150 (checked in emulation only) | LH5801 assembly (the museum's assembler), BASIC | MIT (MicroChess notice) | `sh pc1500/build.sh` |
| [MicroChess for the PC-1500 2026.1](pc1500/microchess-pc1500/README.md) | Sharp PC-1500 without a module | Peter Jennings' MicroChess of 1976, translated instruction by instruction from the 6502 to the LH5801; compared with the original byte for byte (in emulation only) | LH5801 assembly (the museum's assembler) | MIT (MicroChess © 1976 Peter Jennings, used with permission) | `sh pc1500/build.sh` |
| [CalcSim Chess MZ-2500 – 2026.1](mz2500/calcsim-chess-mz2500/README.md) | [Sharp MZ-2500](mz2500/README.md) | a chess program for the MZ-2531 (the MZ-2521 in reduced form): the engine of CalcSim Chess MSX with a platform layer for the MZ-2500, derived from MicroChess; a bootable disk | Z80 assembly (sjasmplus), Python | MIT (MicroChess notice) | `sh mz2500/calcsim-chess-mz2500/build.sh` |
| [CalcSim Chess Amiga 2027 RC1](willi/README.md#calcsim-chess-amiga-500) | Commodore Amiga 500 with 1 MB, Kickstart 1.3 | a chess program with a drawn board, mouse and menu, an opening book, gambits with a lesson, and sound; a release candidate; engine Willi V NNUE 96 with a small neural network; a disk that boots itself (checked in emulation only) | C89, 68000 assembly | MIT | `sh willi/build.sh` |
| [Files for a start floppy: CopyDrawer, DataCache, EnvInRam, mathtrans.library](amiga/README.md) | Commodore Amiga; DataCache for the 68040, mathtrans.library from the 68020 on | three start commands and a library of mathematical functions for a floppy that starts a program without Workbench (checked in emulation only) | C, 68020 assembly | MIT | `sh amiga/build.sh` |
| [CalcSim Chess Amiga UCI 27.1 alpha 1](willi/headless/README.md) | Commodore Amiga, 68000 to 68060, AmigaOS or AROS | the engine of CalcSim Chess Amiga 2027 RC1 without a screen: a UCI program for a shell or for another program (checked in emulation only) | C89, 68000 assembly | MIT, the network's weights also CC BY 4.0 | `python3 willi/headless/build.py` |
| [CalcSim Chess X68000 2026.1](willi/README.md#calcsim-chess-x68000) | Sharp X68000 with 2 MB, Human68k | a chess program with a board of 640 x 480 in fourteen colours, played by mouse or keys, engine Willi II.4 light; a floppy for the second drive beside a Human68k disk (checked in emulation only) | C89, 68000 assembly | MIT | `sh willi/build.sh` |
| [CalcSim Chess Falcon 2026.1](willi/README.md#calcsim-chess-falcon) | Atari Falcon030 with 4 MB, TOS 4 or EmuTOS | the game of the X68000 with the 68030's routines, engine Willi II.4 light, on a VGA monitor, a colour monitor or a television; a floppy, opened from the desktop (checked in emulation only) | C89, 68030 assembly | MIT | `sh willi/build.sh` |
| [BUSTIME 1](falcon/bustime/README.md) | [Atari Falcon030](falcon/README.md) with TOS 4 | measures how much time video and sound take from the processor; reports from real machines are wanted (checked in emulation only) | C, 68030 assembly | MIT | `sh falcon/build.sh` |
| [CalcSim Chess Windows NT 27.1](karl/README.md) | PC with a Pentium Pro, Windows NT 4.0 | a chess program with a window of its own, played by mouse or keys, engine Karl I NN32, a small neural network trained on the games of the engine and its own earlier versions; eight weaker opponents, four languages; a floppy (checked in emulation only) | C89, Pentium Pro assembly | MIT; parts of the compiler's runtime (`NOTICE`) | `sh karl/build.sh` |
| [CalcSim Chess NeXT 2026.3](next/calcsim-chess-next/README.md) | [NeXT, OPENSTEP 4.2](next/README.md) | a chess program with a flat board and one in perspective, two clocks and the move list, engine Willi III.3 (tested in emulation only) | Objective-C, C89, 68040 assembly | MIT | in OPENSTEP (`make`); on a host `sh next/calcsim-chess-next/check.sh` |
| [Drivers for ReactOS: OpenGL on the Matrox Millennium, sound on the CS4232](reactos/README.md) | PC with ReactOS 0.4.16 | an OpenGL driver whose plain triangles the card draws, and wave playback; a CD image (checked in emulation only) | C, Mesa 2.6 | GPL-2.0-or-later; Mesa: GNU Library GPL (`NOTICE`) | `sh reactos/build.sh` |
| [Messiah.app](next/messiah/README.md) | [NeXT, OPENSTEP 4.2](next/README.md) | *Messiah* on the DSP56001 with light on the NeXTdimension; work in progress | Objective-C, DSP56001 assembly | MIT; score data CC BY-SA 4.0 (`NOTICE`) | in OPENSTEP; on a host `sh next/messiah/gen.sh` |
| [HP41CV.app](next/hp41cv/README.md) | NeXT, OPENSTEP 4.2 | an HP-41CV with printer, card reader and modules, its processor modelled in portable C89 | Objective-C, C89 (m68k) | MIT; the prebuilt bundle's ROM images © Hewlett-Packard | in OPENSTEP (`make`); on a host `sh next/hp41cv/check.sh` |

Shared parts: [`leo/`](leo/README.md), LEO, the 6502 chess engine of the C64, C128, VC 20, PET and NES programs (one
source with a build option per machine), [`xaver/`](xaver/README.md), Xaver, the Z80 chess engine of the MSX, ZX
Spectrum, Jupiter Ace and CPC programs (one source with a build option per machine), [`willi/`](willi/README.md), Willi, the chess engine of the 68k machines (C89 with hand-scheduled
68000 and 68020-040 assembly; one source tree for the programs on the NeXT, the DIAB DS90, the Amiga 500, the
X68000 and the Falcon), [`karl/`](karl/README.md), Karl, the 32-bit x86 chess engine for Windows NT 4.0 and the source of its chess program (C89
with assembly for the Pentium Pro), [`simon/`](simon/README.md), Simon, a chess engine in C for embedded
devices, first the ESP32 in a robotic chess board (version 0.1, in development), and [`shared/`](shared/README.md) (the Messiah score's event lists, the Poly-88 tape writer). Host
tools: [`tools/`](tools/README.md) (the pinned assemblers, the tape writers and `rom-check`).

## Neural networks and method

[`networks/`](networks/README.md) holds neural networks trained for the chess engines of this repository, among them
those that failed, and [`training/`](training/README.md) the programs that trained and checked them.
[The article on small networks](training/article/README.md) explains them from the first addition to the finished file.
[`METHOD.md`](METHOD.md) describes how a change to an engine is tested. The programs in `training/` are MIT; the texts
and the networks in `networks/` are CC BY 4.0, with credits in [`networks/CREDITS.md`](networks/CREDITS.md).

## Repository layout

```
README.md, LICENSE, build.sh        this overview, the MIT licence, the build of everything
<machine>/                          one folder per machine: altair, poly88, t100, ibm5100, micral-n,
                                    datapoint2200, msx, zx, ace, cpc, c64, c128, vc20, pet, nes, pc1500, mz2500, coco3,
                                    amiga, falcon, next
  README.md                         the machine, its programs, how to run and build them
  build.sh                          builds every program of the machine and checks every image
  images/                           the ready-to-run images (tapes, disks, cartridges) and their SHA256SUMS
  docs/                             write-ups that cover more than one program (where there are any)
  <program>/                        one folder per program
    README.md                       what it is, Run it, Build it, Licence
    PROVENANCE                      who wrote what, when, from which sources
    LICENSE, NOTICE                 the licence, and the terms of anything not the project's own
    CHANGELOG.md                    its versions
    build.sh (or build.ts)          the build entry point; it compares its products with the published images
    roms/                           only if the program needs a ROM: the manifest and the placeholders
leo/                                LEO, the 6502 chess engine: one tree for every 6502 machine's chess program
xaver/                              Xaver, the Z80 chess engine: one tree for the MSX, ZX Spectrum, Jupiter Ace and CPC programs
willi/                              Willi, the 68k chess engine: one tree for every 68k machine's chess program
franz/                              Franz, the MC6809 and HD6309 chess engine, and the source of the Tandy Color Computer 3's chess program
karl/                               Karl, the 32-bit x86 chess engine, and CalcSim Chess for Windows NT 4.0
simon/                              Simon, the chess engine for embedded devices, first the ESP32 (in development)
networks/                           the chess engines' neural networks, one page per engine
training/                           the programs that trained and checked them
shared/                             code and data used by programs on several machines
tools/                              the host tools the builds run, pinned
```

`sh build.sh` builds every machine in turn (`sh build.sh msx c64` builds those two) and ends with the ROM rules'
check. The tools each machine needs are listed at the top of its `build.sh`: Node.js 22.18 or newer and Python 3
everywhere; Rust for the IBM 5100, the Micral N, the Datapoint 2200 and the MSX; sjasmplus 1.21.0 and Pillow for the
MSX and the MZ-2500; ACME 0.97 for LEO (`sh leo/build.sh`), the C128 and the NES; ACME 0.97 and VICE's `c1541` for the C64, the VC 20
and the PET; a C compiler for the NeXT host checks and for Willi (`sh willi/build.sh`; with GNU
binutils and gcc for m68k and Rust it also runs the engine on the 68k models of `tools/m68k-run`); a C compiler with its
32-bit C library for Karl (`sh karl/build.sh`); gcc and binutils for m68k and a C compiler with libquadmath for the Amiga's
start files (`sh amiga/build.sh`); gcc and binutils for m68k for the Falcon (`sh falcon/build.sh`). Continuous integration (`.github/workflows/verify.yml`)
runs the same builds, one machine (and Willi and Karl) per job.

Where a program differs from the pattern, its README says so: the Datapoint 2200 tapes are in
`datapoint2200/calcsim-chess-datapoint2200/build/` with their `SHA256SUMS`, the T100, Altair and Poly-88 programs
build with `build.ts` under Node.js, and the NeXT programs build only inside OPENSTEP with NeXT's own Developer
tools.

## Rules

- Only the project's own work. No ROMs, no third-party code, no manufacturer software, no scans. The exceptions are
  set out below.
- Every program builds from this repository alone, and the build reproduces the published image byte for byte.
- A release is a tag. Consumers pin a release by SHA-256.
- Changes arrive as pull requests.

## ROMs and copyrighted material

### ROMs: patches and placeholders, never the ROM

A program that needs a ROM image (a system ROM it patches, a character generator whose font it shows, firmware its
test vectors run on) ships only what the project wrote: its own code, or a patch (a diff) against the ROM. The ROM
itself is never committed. Instead, the program's folder holds a `roms/` directory:

- one placeholder per ROM, `roms/<file>.REQUIRED.md`, giving the expected file name (and the other names it is
  known by), its size, its SHA-256 and SHA-1, the machine and the part it comes from, what the program needs it
  for, and the catalogue entries under which the dump is described, such as a MAME set's ROM name or a TOSEC entry.
  It names the catalogue entry and never links to a copy;
- `roms/manifest.json`, the same facts for the build; the placeholders are written from it
  (`tools/rom-check/rom_check.py placeholders --write`), so the two always agree.

The user obtains the ROM from their own hardware or from a source they are entitled to use, and puts it in `roms/`
(or names it in the environment variable the placeholder gives). Before a build uses it, `tools/rom-check` checks
its size and SHA-256 and, if it is missing or different, says which file it expected and where it is catalogued.
`.gitignore` keeps every other file in a `roms/` folder out of git, and `rom_check.py lint`, run by `build.sh` and in
CI, fails if a ROM folder tracks anything else or if any tracked file has the bytes of a listed ROM under whatever
name. How to add a ROM folder: [`tools/rom-check/README.md`](tools/rom-check/README.md).

| Folder | ROM | Needed for |
|---|---|---|
| [`msx/turbor-english-translation/roms/`](msx/turbor-english-translation/roms/) | the Panasonic FS-A1ST and FS-A1GT firmware (Japanese), required | the English translation's patches apply to them |
| [`msx/csterm/roms/`](msx/csterm/roms/) | the C64 character ROM 901225-01, optional | the full images with the PETSCII mode |
| [`c64/messiah/roms/`](c64/messiah/roms/) | the C64 character ROM 901225-01, optional | making the credits screen again |
| [`next/hp41cv/ROMs/`](next/hp41cv/ROMs/) | the HP-41CV system ROMs and five module ROMs | the app built from source, and its test vectors |

(`next/hp41cv` keeps its folder's published name, `ROMs/`.)

### ROM images in a prebuilt bundle

One prebuilt bundle carries a manufacturer's ROM images, so that it runs out of the box (project decision
11 Dec 2026): `next/images/HP41CV-1.0.2.tar` holds the HP-41CV ROM images, Hewlett-Packard's copyright, in
`HP41CV.app/Resources/ROMs`. The rules for it:
- the ROM images are only in the prebuilt bundle, never in the source tree; a build from the sources needs the
  user's own (`next/hp41cv/ROMs/`);
- the executable in the bundle builds from this repository alone, byte for byte; the bundle adds the ROM images,
  each pinned by its SHA-256 (`next/hp41cv/GENERATED.sha256`, `next/hp41cv/ROMs/manifest.json`);
- the program's `NOTICE` credits the copyright holder, says the files are not under the MIT licence and offers
  withdrawal to any rights holder who objects; its `PROVENANCE` names the source and the checksums of every file.

### Reconstructions, analyses and third-party material

Some programs here reconstruct historic software, and some folders analyse it.

**Historic third-party code** may appear only:
- as a labelled scientific analysis of a historic work, or as a component of a reconstruction;
- credited to its owner, and under its owner's copyright, not the MIT licence.

Where it appears:
- a `NOTICE` file in its folder names the files, the owner, the source it was recovered from and its status;
- the reconstruction that uses it names it in its README.

The project's annotations to such code are CC BY 4.0.

**Historic programs printed as listings**: a program its publisher printed in full as an object or source listing
may be transcribed from the printed pages and published for its history, under its owner's copyright, when its
folder:
- quotes every copyright notice of the publications verbatim and states the rights situation neutrally;
- marks every change to the printed program with its source and reason;
- offers withdrawal to any rights holder who objects.

The first is SCELBAL (Scelbi, 1976–77) in `micral-n/scelbal/`.

**A replica part** (a card or device designed by the project where no original survives or was documented) is
allowed when two conditions hold:
- the program runs on the documented machine fitted with that part, and on the emulator;
- the part is documented in the program's folder and labelled as a replica wherever it appears.

**Free third-party data in the programs.** A program may include third-party *data* (score data, type, pictures,
texts) under a free licence that permits redistribution, such as CC BY, CC BY-SA or the SIL Open Font Licence:
- the licence's text is included next to the data, and the program's `NOTICE` names the files, the owner, the
  source and the licence (the attribution);
- where the licence asks for it (CC BY-SA), what is made from the data carries the same licence, as the `NOTICE`
  says;
- data whose licence does not permit redistribution is linked, never copied.

The rules for code are unchanged.

## Licence

Code is MIT (see `LICENSE`). Documentation, write-ups and the neural networks in `networks/` are CC BY 4.0. Recorded test vectors and traces are CC0.
Historic third-party code keeps its owner's copyright, as its folder's `NOTICE` says, and so do the HP-41CV ROM
images in `next/images/HP41CV-1.0.2.tar`. The folder `reactos/` has its own
licence, the GNU General Public License, version 2 or later. Each program's README and `NOTICE` name anything it carries under
another licence.
