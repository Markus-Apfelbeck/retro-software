# The Altair 8800 Teletype programs of 2026

New 8080 machine code of 2026 for the MITS Altair 8800 and 8800b, with a Teletype ASR-33 as the console. One
source tree (`asm/`), one build, six products: five programs on paper tape and the 39-byte tape bootstrap that
loads them.

| Program | Tape (`../images/`) | Run it | Build it |
|---|---|---|---|
| Altair Sings Christmas Carols | `altair-play.tap` | [Run it](#altair-sings-christmas-carols-run-it) | [Build it](#build-it) |
| The Altair's Christmas Card | `christmas-card.tap` | [Run it](#the-altairs-christmas-card-run-it) | [Build it](#build-it) |
| Teletype Compositions | `teletype-compositions.tap` | [Run it](#teletype-compositions-run-it) | [Build it](#build-it) |
| The Altair at Ten Characters a Second | `altair-at-ten-cps.tap` | [Run it](#the-altair-at-ten-characters-a-second-run-it) | [Build it](#build-it) |
| The Paper-Tape Banner | `tape-banner.tap` | [Run it](#the-paper-tape-banner-run-it) | [Build it](#build-it) |
| Teletype tape bootstrap | `teletype-tape-bootstrap.bin` | [Run it](#the-teletype-tape-bootstrap) | [Build it](#build-it) |

How each was made, with the measurements: `../docs/how-the-programs-were-made.md`.

## The Teletype tape bootstrap

The bootstrap is 39 bytes at 0000H (`asm/boot.a80`). It reads a tape through the Teletype's reader on the 88-SIO
at 00H/01H (Rev 1 status: bit 0 of port 00H is 0 when a byte has come in), skips the blank leader, takes one byte
with the number of 16-byte blocks, stores the blocks from 0100H upwards and jumps to 0100H. Every tape here has
that form: 40 blank rows, the block count, the program, a check byte that makes the 8-bit sum of the image zero
(each program checks it), 40 blank rows.

The bootstrap in octal, as keyed in (`dist/boot.txt` after a build):

```
000000: 041 000 001 333 000 017 332 003
000010: 000 333 001 267 312 003 000 107
000020: 333 000 017 332 020 000 333 001
000030: 167 043 175 346 017 302 020 000
000040: 005 302 020 000 303 000 001
```

### Keying it in (real machine and exhibit alike)

1. STOP, then RESET.
2. Set the address switches A15-A0 to 000000 and press EXAMINE.
3. Set the data switches A7-A0 to the first byte (041) and press DEPOSIT; for each further byte set the switches
   and press DEPOSIT NEXT. 39 bytes in all.
4. Set the address switches to 000000 again and press EXAMINE (the lamps show 041 at address 000000).

Then put a program's tape in the reader, press RUN on the front panel and start the reader. The tape reads at ten
characters a second; the program starts by itself when its last block is in.

## Altair Sings Christmas Carols (run it)

Handel's "For unto us a child is born" (*Messiah*) on PAiA's 8780 Equally Tempered D/A converter at the Altair's
88-PIO, with a fast arpeggio for the chords: the score of Poly-88 Sings Christmas Carols' carol 6, compiled to the
same note events (`asm/play.inc`).

- **Needs:** 16 KB; the Teletype on the 88-SIO at 00H (110 baud); PAiA's 8780 on an 88-PIO at 004/005 octal
  (D0-D5 the semitone, D6 the trigger); the bootstrap keyed in at 0000H.
- **In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/altair?software=altair.program.altair-play&do=start),
  or the Library's *Altair Sings Christmas Carols* and *Run*: the exhibit attaches the 8780, keys the bootstrap in
  on the panel, reads the tape at full speed and presses RETURN at real speed. By hand: Machine › Hardware add-ons,
  attach the PAiA 8780; insert `altair-play.tap` into the paper-tape reader; key the bootstrap in as above; RUN;
  start the reader.
- **On the real machine:** key the bootstrap in, load `altair-play.tap` (3,937 bytes, about 6.5 minutes at 10
  characters a second) in the Teletype's reader, RUN, start the reader.
- **What it shows:** the Teletype prints `ALTAIR SINGS CHRISTMAS CAROLS - THE PAIA 8780 ON THE 88-PIO`, the carol's
  title, composer and edition, `ANY KEY STOPS THE MUSIC.` and `LOADED. PRESS RETURN TO PLAY.` RETURN starts the
  carol (251 seconds); `FINE.` ends it. Any key stops the music.

## The Altair's Christmas Card (run it)

A Christmas card on the Teletype: a tree drawn in up to three overstrikes, MERRY CHRISTMAS in big letters made of
their own characters, the bell.

- **Needs:** 16 KB; the Teletype on the 88-SIO at 00H; the bootstrap at 0000H.
- **In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/altair?software=altair.program.christmas-card&do=start),
  or the Library's *The Altair's Christmas Card* and *Run*. By hand: insert `christmas-card.tap` into the reader,
  key the bootstrap in, RUN, start the reader.
- **On the real machine:** the bootstrap, then `christmas-card.tap` (1,297 bytes, 130 seconds) in the reader; RUN.
- **What it shows:** the tree, then `MERRY` and `CHRISTMAS` seven lines high, `AND A HAPPY NEW YEAR - CHRISTMAS
  2026` and `FROM THE ALTAIR 8800 AND THE CALCULATOR AND COMPUTER MUSEUM`; the bell rings three times. Tape and
  card take 391 seconds.

## Teletype Compositions (run it)

Generative art on the Teletype: the sense switches A15-A8 give a number 0-255, and the number a composition of
figures (discs, rings, bars) over a ground, each cell computed as its line prints.

- **Needs:** 16 KB; the Teletype on the 88-SIO at 00H; the bootstrap at 0000H.
- **In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/altair?software=altair.program.teletype-compositions&do=start),
  or the Library's *Teletype Compositions* and *Run*. By hand: insert `teletype-compositions.tap`, key the
  bootstrap in, RUN, start the reader.
- **On the real machine:** the bootstrap, then `teletype-compositions.tap` (1,297 bytes, 130 seconds); RUN.
- **What it shows:** `TELETYPE COMPOSITIONS - THE ALTAIR 8800, 2026` and `SET THE SENSE SWITCHES (A15-A8) AND PRESS
  RETURN.` Set the switches (for example 00100101), press RETURN: `COMPOSITION 37` and the picture (209 seconds for
  37). RETURN again with the same switches gives the next number.

## The Altair at Ten Characters a Second (run it)

The Altair prints its own front panel on the Teletype: 60 x 15 cells in up to three overstrikes, with the lamps of
a running moment.

- **Needs:** 16 KB; the Teletype on the 88-SIO at 00H; the bootstrap at 0000H.
- **In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/altair?software=altair.program.altair-at-ten-cps&do=start),
  or the Library's *The Altair at Ten Characters a Second* and *Run*. By hand: insert `altair-at-ten-cps.tap`, key
  the bootstrap in, RUN, start the reader.
- **On the real machine:** the bootstrap, then `altair-at-ten-cps.tap` (881 bytes, 88 seconds); RUN.
- **What it shows:** `THE ALTAIR 8800, PRINTED BY ITSELF AT TEN CHARACTERS A SECOND`, the credit line, then the
  panel; 257 seconds with the tape.

## The Paper-Tape Banner (run it)

Type a message: the Altair punches it along the paper tape in letters of holes, then prints it big on the paper.

- **Needs:** 16 KB; the Teletype with its punch on the 88-SIO at 00H; the bootstrap at 0000H.
- **In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/altair?software=altair.program.tape-banner&do=start),
  or the Library's *The Paper-Tape Banner* and *Run*. By hand: insert `tape-banner.tap`, key the bootstrap in,
  RUN, start the reader.
- **On the real machine:** the bootstrap, then `tape-banner.tap` (1,105 bytes, 111 seconds); RUN.
- **What it shows:** `THE ALTAIR'S PAPER-TAPE BANNER` and `MESSAGE (UP TO 12 CHARACTERS)? `. Type the message
  (RUB OUT takes a character back) and RETURN; `TURN THE PUNCH ON, THEN PRESS RETURN.`; the punch writes the
  letters into the tape; `WHEN THE PUNCH STOPS, TURN IT OFF AND PRESS RETURN.`; then the message prints six
  letters to a row, each letter made of its own character.

## Build it

**Tools (pinned, in this repository):** Node.js 22.18 or newer (it runs the TypeScript build as it is, by type stripping); the ASM80 assembler 1.11.14 (Martin Maly, MIT), a pinned copy in `tools/asm80` with its three small dependencies. Nothing is installed. For the picture data only:
Python 3 with Pillow (see below). `npm ci` is needed only for the tests (vitest; see `tools/asm80/README.md` for
why it is not copied here).

**One command** (from the repository's root):

```sh
sh altair/build.sh     # builds every Altair program and checks every image byte for byte
```

`node build.ts dist` in this folder (also `npm run build`) writes `dist/<name>.tap` (the tape), `.bin` (the image
at 0100H) and `.lst` (the assembler's listing) for each program, and `boot.bin`, `boot.lst`, `boot.txt` for the
bootstrap. The products and their SHA-256 (also in `../images/SHA256SUMS`):

| Built file | Image | SHA-256 |
|---|---|---|
| `dist/altair-play.tap` | `altair-play.tap` | `3d1e902d46ce9be58840223471417ccf61f5fa6846e2bc8da658d696792d87d8` |
| `dist/christmas-card.tap` | `christmas-card.tap` | `07854df14eb54a81c9707a9e7c5057e314859e7d2d5ba94867856d43960d0211` |
| `dist/teletype-compositions.tap` | `teletype-compositions.tap` | `531ae07ef455e3ed754b05a1b31336c70ae76a26aa7511a0de95a1ac6144d760` |
| `dist/altair-at-ten-cps.tap` | `altair-at-ten-cps.tap` | `33727895bf894df3191e26fc86411a8fcf78b93d5343818c61742c6d94ead398` |
| `dist/tape-banner.tap` | `tape-banner.tap` | `42495cae4ca34e12deae1b7120eee5125d8c02f826aa31419bce72f1ef3cd2fc` |
| `dist/boot.bin` | `teletype-tape-bootstrap.bin` | `a196910f4c002c341958fc27bce455cad7008db2fa73e72090dac1d2aea677f7` |

**Verify:** `sh altair/build.sh` compares each built file with its image (`cmp`) and runs `sha256sum -c` on
`../images/SHA256SUMS`; it ends with "the programs and their tapes are reproduced byte for byte". By hand:
`cd altair/images && sha256sum -c SHA256SUMS`.

**Generated sources:** `asm/play.inc` (the carol's note events) is written from the Poly-88 player's score by
`node play-inc.ts`, byte for byte the same file. The pictures' data (`asm/picture.inc`, `asm/tree.inc`,
`asm/font.inc`, `asm/overstrike.inc`) are written by `picture/*.py` (Python 3 with Pillow; the glyph measurement
uses the DejaVu Sans Mono font installed on the system). Both are committed, so the build itself needs neither.

**Linux, macOS, Windows:** the Node build runs the same on all three (`node build.ts dist` works in any shell). `build.sh` needs a POSIX shell with `cmp`
and `sha256sum`: on macOS use `shasum -a 256 -c` if `sha256sum` is missing; on Windows run it in Git Bash or WSL,
or run `npm run build` here and compare with `certutil -hashfile <file> SHA256`.

## Licence

MIT (`LICENSE`), the project's own work of 2026, except the note events of the carol in `asm/play.inc` (and the
carol as built into `altair-play.tap`): derived from Nicolas Sceaux's LilyPond edition of Handel's *Messiah*
(github.com/nsceaux/nenuvar, commit 4a3ac1ba1992), licensed **CC BY-SA 4.0**. The overstrike picture technique
follows Hugh Pyle's ASR-33 write-up (an idea; no code taken). ASM80 (MIT) is
in `tools/asm80` with its licence (`tools/asm80/NOTICE`).

## Provenance

`PROVENANCE`. Imported on 8 Dec 2026 from the project's source of the library packs; the images are byte for byte
the media of the packs `altair.program.altair-play` 1.0.4, `altair.program.christmas-card` 1.0.2,
`altair.program.teletype-compositions` 1.0.2, `altair.program.altair-at-ten-cps` 1.0.2,
`altair.program.tape-banner` 1.0.3 and `altair.program.teletype-tape-bootstrap` 1.0.1.
