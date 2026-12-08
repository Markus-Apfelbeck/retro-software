# Altair Speaks

Type English on the Teletype and the Votrax SC-01 on PAiA's SS-100 says it, the words printed as they are spoken,
with the chip's phoneme names under them. Two voices, 1976 (the NRL rules as published) and 2026 (the project's
improved rules on the same chip). New 8080 machine code of 2026 for the MITS Altair 8800 and 8800b: Poly-88
Speaks' engine (`../../poly88/poly-88-speaks`, unchanged) with the Altair's side, on paper tape.

## Run it

**Needs:** 32 KB; a Teletype ASR-33 (or an ADM-3A) on the 88-SIO at 00H (110 baud); PAiA's SS-100 with its data
port at 30H and its parameter port at 31H, its interrupt jumper on PINT (the bus's INT, which the 8800 answers with
RST 7); the Teletype tape bootstrap keyed in at 0000H (`../altair-programs/README.md`, *The Teletype tape
bootstrap*).

**In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/altair?software=altair.program.altair-speaks&do=start),
or the Library's *Altair Speaks* and *Run*: the exhibit attaches the SS-100, keys the bootstrap in on the panel,
reads the tape at full speed and presses RETURN at real speed. By hand: Machine › Hardware add-ons, attach PAiA's
SS-100; memory 32 KB; insert `altair-speaks.tap` into the paper-tape reader; key the bootstrap in; RUN; start the
reader.

**On the real machine:** key the bootstrap in, put `altair-speaks.tap` in the Teletype's reader, RUN and start the
reader. The tape is 17,014 bytes, about 28 minutes at ten characters a second. The bootstrap loads a 97-byte loader
at 0100H; the loader reads the program (16,818 bytes at 0200H), checks its sum and starts it.

**What it shows:** `ALTAIR SPEAKS - PAIA'S SS-100 AND THE VOTRAX SC-01 ON THE ALTAIR 8800` and `LOADED. PRESS
RETURN TO HEAR ME.` After RETURN it greets in both voices ("Hi, my name is Altair. How can I help?"), printing
`VOICE: 2026` and the `>` prompt. Type a line and RETURN: it is spoken and printed word by word, numbers in words
in the 2026 voice (`MERRY CHRISTMAS 1976` prints as `MERRY CHRISTMAS ONE THOUSAND NINE HUNDRED SEVENTY SIX`).
RETURN alone repeats, ESC changes the voice, CTRL-C stops.

## Build it

**Tools (pinned, in this repository):** Node.js 22.18 or newer (it runs the TypeScript build as it is, by type stripping); the ASM80 assembler 1.11.14 (Martin Maly, MIT), a pinned copy in `tools/asm80` with its three small dependencies. The build reads Poly-88 Speaks' engine and tables (`../../poly88/poly-88-speaks`), the Poly-88
player's assembler wrapper and the Teletype tape format of `../altair-programs`.

**One command** (from the repository's root): `sh altair/build.sh`.

`node build.ts dist 1.0.1` in this folder (also `npm run build`) writes `dist/altair-speaks-1.0.1.tap` and the
two listings (program and loader):

| Built file | Image (`../images/`) | SHA-256 |
|---|---|---|
| `dist/altair-speaks-1.0.1.tap` | `altair-speaks.tap` | `2878ed27ea5d56ab20f629d2820a024adcdbe5be264efe3f38fef654f20970c2` |

**Verify:** `sh altair/build.sh` compares the tape with the image and checks `../images/SHA256SUMS`.

**Linux, macOS, Windows:** the Node build is the same everywhere; `build.sh` needs a POSIX shell (macOS:
`shasum -a 256 -c`; Windows: Git Bash or WSL).

## How it was made

- The Altair's side (`asm/altair.a80`) is the console on the 88-SIO, polled, a line-by-line output that a Teletype
  at ten characters a second and an ADM-3A both show, and the SS-100's interrupt on RST 7 (0038H, which the program
  fills with a JMP). The engine (`normal.inc`, `engine.inc`, `isr.inc` and the tables) is Poly-88 Speaks'
  unchanged; moving `normal.inc` and `isr.inc` out of Poly-88 Speaks left its tape byte for byte the same.
- The Altair adds one word to its own dictionary: ALTAIR (`'AE L T EH R`).
- The tape: 40 blank rows, the bootstrap's block count, the loader's 7 blocks, the program's length (low, high),
  its bytes, a check byte that makes their 8-bit sum zero, and 40 blank rows.
- Measured in the emulator: the tape loads in 1,700 machine-seconds; the card stays silent until RETURN; both
  voices greet; the year prints in words.
- One trap on the way: ASM80's symbols ignore case, so a label `rst7` was the EQU `RST7` (0038H), and the vector
  jumped to itself. The handler's label is `intr`.

## Licence

MIT (`LICENSE`), the project's own work of 2026. The letter-to-sound rules it carries are NRL Report 7948 (1976) as
transcribed by Greg Kennedy, under the Unlicense, and the dictionary includes words of the New General Service List
(CC BY-SA 4.0), as `../../poly88/poly-88-speaks/README.md` sets out.

## Provenance

`PROVENANCE`. The image is byte for byte the medium of the library pack `altair.program.altair-speaks` 1.0.1.
