# The Altair 8800 programs of 2026

**Run online:** available when the exhibit opens to the public.

## What it is

New 8080 machine code of 2026 for the MITS Altair 8800 and 8800b. One source tree, six products:

| Product | Library pack (id, version) | Ready file |
|---|---|---|
| **Altair Sings Christmas Carols** (formerly Altair Play): Handel's "For unto us" on PAiA's 8780 at the 88-PIO | `altair.program.altair-play` 1.0.2 | `ready/altair-play.tap` |
| **The Altair's Christmas Card**: a tree in overstrikes, big letters, the bell, on the Teletype | `altair.program.christmas-card` 1.0.2 | `ready/christmas-card.tap` |
| **Teletype Compositions**: generative art on the Teletype | `altair.program.teletype-compositions` 1.0.2 | `ready/teletype-compositions.tap` |
| **The Altair at Ten Characters a Second**: an overstrike picture | `altair.program.altair-at-ten-cps` 1.0.2 | `ready/altair-at-ten-cps.tap` |
| **The Paper-Tape Banner**: big letters punched into tape | `altair.program.tape-banner` 1.0.3 | `ready/tape-banner.tap` |
| **Teletype tape bootstrap**: the 39-byte loader keyed in at 0000h | `altair.program.teletype-tape-bootstrap` 1.0.1 | `ready/teletype-tape-bootstrap.bin` |

## Ready to run

| File | sha256 |
|---|---|
| `ready/altair-at-ten-cps.tap` | `33727895bf894df3191e26fc86411a8fcf78b93d5343818c61742c6d94ead398` |
| `ready/altair-play.tap` | `d09079100c0a7df70ed7afb316469090ee7ea4011bf064c8ea196b20bd386ae6` |
| `ready/christmas-card.tap` | `07854df14eb54a81c9707a9e7c5057e314859e7d2d5ba94867856d43960d0211` |
| `ready/tape-banner.tap` | `42495cae4ca34e12deae1b7120eee5125d8c02f826aa31419bce72f1ef3cd2fc` |
| `ready/teletype-compositions.tap` | `531ae07ef455e3ed754b05a1b31336c70ae76a26aa7511a0de95a1ac6144d760` |
| `ready/teletype-tape-bootstrap.bin` | `a196910f4c002c341958fc27bce455cad7008db2fa73e72090dac1d2aea677f7` |

Each file is listed in `../READY.sha256` too. `npm run verify` at the repository's root builds the program
and checks that the ready files are byte for byte what the build writes.

## How to build

```sh
npm ci                     # once, at the repository's root
cd altair/altair-programs
npm run build              # writes dist/: <name>.tap, .bin, .lst for each program; boot.bin, boot.lst, boot.txt
```
`asm/play.inc` (Altair Sings Christmas Carols' note events) is generated from the score of Poly-88 Sings Christmas Carols:
`npx vite-node play-inc.ts` writes it again, byte for byte the same. The pictures' `.inc` data come from
`picture/*.py` (Python 3 with Pillow; the glyph measurement uses the DejaVu Sans Mono font installed on the
system, not shipped here).

The build is reproducible: the same sources give the same bytes, on any machine with Node 22.18 or newer.

## How to run it

- **Machine:** an Altair 8800 or 8800b, 1 KB from 0000h is enough for the bootstrap, the programs load at 0100h;
  a Teletype ASR-33 (or any terminal with a paper-tape reader) on an 88-SIO at the console address 00h/01h
  (Rev 1 status). Altair Sings Christmas Carols also needs PAiA's 8780 D/A on an 88-PIO at 004/005 octal.
- **Load:** key in the bootstrap at 0000h on the front panel (`dist/boot.txt` is its octal listing), put
  the program's tape in the reader, RUN. The tape is the `.tap` file's bytes as punched: a blank leader,
  one byte with the number of 16-byte blocks, the blocks for 0100h upwards (their 8-bit sum is zero), a
  blank trailer. The bootstrap starts the program at 0100h.
- **In our emulator:** the museum's Altair exhibit holds every one of these as a library pack; there they are
  started from the Software tab, which plays the steps above for you.

## Licence

MIT (`LICENSE`), our own work of 2026, except:

- **Carol 6 of the score ("For unto us", the only piece of Altair Sings Christmas Carols):** the note events in `asm/play.inc` are
  derived from Nicolas Sceaux's LilyPond edition of Handel's *Messiah* (github.com/nsceaux/nenuvar, commit
  4a3ac1ba1992), licensed **CC BY-SA 4.0**. That file is under CC BY-SA 4.0; the program around it is MIT.
- The picture technique follows Hugh Pyle's ASR-33 "asciiart" write-up (an idea, no code taken).
- ASM80 1.11.14 (Martin Maly, MIT) is the assembler, installed from npm at build time, not shipped here.

## Provenance

Imported on 25 Nov 2026 from the calculator and computer museum project's repository (`tools/altair-programs` at main 4498714c9); the ready files are byte for byte the files of the library packs listed above.
