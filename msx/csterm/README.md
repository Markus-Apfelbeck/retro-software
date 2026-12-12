# CSTERM

The project's terminal program for the MSX: MSX1 to the turbo R, at its fullest on the turbo R.
It speaks ANSI-BBS and VT100/VT102, shows Shift-JIS with kanji from the machine's own kanji ROM,
transfers files by XMODEM (with CRC and 1 KB blocks) and ZMODEM, and talks through the standard MSX RS-232C cartridge
(its extended BIOS, MSX-Datapack Vol. 2 part 7). Its menus speak English, Japanese, German and French.

Written in December 2026 by the project. Status: everything described here works on the emulated turbo R (the
Panasonic FS-A1GT); the source is that of 7 December 2026. How it was designed and built, and how it is tested: [docs/BUILD-NOTE.md](docs/BUILD-NOTE.md) (the build note)
and [docs/GRID.md](docs/GRID.md) (the character grid in RAM, for checks from outside).

**Run online:** coming soon. CSTERM will be in the library of the MSX exhibit on exhibit.nullo.de (it needs the
RS-232C cartridge and the modem's network); the link will be added here then.

## The images

| Image | Size | sha256 | What |
|---|---|---|---|
| `../images/CSTMGNP.ROM` | 131,072 | `745644552eea4e387bb08bdd3e0d8b1d2591592aff107ee9f58828af77347608` | the 128 KB ASCII16 MegaROM, everything but PETSCII |
| `../images/CSTERMNP.ROM` | 32,768 | `011acdd3f19c62551c4cc697babe3f02fcd815839bf5ad8e052c4faeed48a416` | the 32 KB cartridge, everything but PETSCII and ZMODEM send |

These two are ready to run and are built with no ROM content at all. The PETSCII mode draws the Commodore 64's
screen in the C64's own font, from its character ROM 901225-01; that ROM is not ours to publish, so the published
images are the same program without the PETSCII mode (`PETFONT 0`: CTRL+F1 then goes between Shift-JIS and code
page 437 only). Most of the project's checks on the emulated turbo R run builds of exactly this kind.

The full images, with PETSCII, are built by anyone who has that ROM (*Build it*); this source gives these bytes:

| Image | sha256 (`FULL-IMAGES.sha256`) |
|---|---|
| `CSTERM.ROM` (32 KB) | `8bb99d137a6fdc2c960ae5b46be6d4e513b2003af88a1f26dbad2ab989068a30` |
| `CSTERMMG.ROM` (MegaROM) | `16f5b14be9cc51cb4fd28e9e8671d9fc5d37f750a91416d03f0bae4bd0189f00` |

## Run it

CSTERM needs an MSX with the standard MSX RS-232C cartridge (its extended BIOS) and, to reach a board, a modem on
the cartridge's port. Without an RS-232C cartridge it says so. It starts by itself once the MSX has set up every
cartridge (the H.STKE hook), so the RS-232C cartridge may be in any slot.

**In the exhibit, from the library** (once CSTERM is in the library): open the MSX exhibit on the
FS-A1GT, then its library, and choose *CSTERM*; *Run* puts the RS-232C cartridge into slot 1 with the modem on its
port, CSTERM into slot 2 and a blank disk into drive A:, and switches the machine on. The modem calls real boards only
once its Network is turned on (the modem's own tab).

**In the exhibit, by hand:** insert the ROM into a cartridge slot (the MegaROM as ASCII16, the 32 KB image as a plain
ROM), attach the RS-232C cartridge and the modem, and switch on.

**On a real MSX:** write the MegaROM to a flash cartridge that maps it as a 128 KB ASCII16 MegaROM, or the 32 KB
image to a plain 32 KB ROM cartridge (4000h-BFFFh); put it and an RS-232C cartridge into the slots, and switch on. The line runs at 9600 bit/s at the
start; CTRL+F4 changes it.

**What the screen shows.** After the BIOS's start, the screen turns to 80 columns by 24 rows plus the key line at
the bottom (SCREEN 7 with interlace, so kanji keep their full height): the character set, the flags and the labels
of F1-F5. The menus follow the machine's language (Japanese on a Japanese MSX). F2 dials (a number, RETURN); what the
board sends appears in colour; ZMODEM downloads start by themselves and go to drive A:.

CSTERM contains no credentials of any kind: no board's number, name or password is in the program or this
repository.

## Build it

**Tools** (free software; none is needed from outside this folder but Rust itself):

| Tool | Version checked | What for |
|---|---|---|
| Rust (`cargo`, `rustc`) | 1.100, stable | builds `asm/` (z80asm) and `build/` (csterm-build); no crates from outside (`Cargo.lock`) |
| Python 3 | 3.13 (standard library) | only to check the generated tables (`msg/*.py` write `src/*.inc`) |

**One command** (from the repository root or this folder):

```
sh msx/csterm/build.sh
C64_CHARGEN=/path/to/901225-01.bin sh msx/csterm/build.sh     # also the full images, with PETSCII (or: the ROM in roms/)
```

It builds the assembler and the builder (offline, locked), runs their tests and the assembler's cross-check corpus
(`asm/xcheck`), builds the images without PETSCII into a temporary folder and compares them with `../images/`, byte
for byte, checks `../images/SHA256SUMS`, and makes the generated tables again from `msg/` and compares them. With
the C64 character ROM 901225-01 in `roms/` or named in `C64_CHARGEN` (described in
[`roms/901225-01.bin.REQUIRED.md`](roms/901225-01.bin.REQUIRED.md); `tools/rom-check` verifies it first) it also
builds the full images and checks them against `FULL-IMAGES.sha256`.

**By hand:**

```
cargo run --release -p csterm-build -- --no-petscii out    # out/CSTERMNP.ROM, out/CSTMGNP.ROM, out/SHA256SUMS
cargo run --release -p csterm-build -- out FONT            # out/CSTERM.ROM, out/CSTERMMG.ROM (FONT: the C64 character ROM)
cargo test                                                 # the assembler's and the builder's tests
```

**Platform notes.** Linux, macOS and Windows (with a POSIX shell for `build.sh`; `cargo` alone builds everywhere).
No network is needed. The emulator checks of CSTERM (the turbo R runs, the test boards, the transfers) are not part
of this repository.

## The tree

| Path | What |
|---|---|
| `asm/` | `z80asm`, the Z80 / R800 assembler the program is built with (Rust, no dependencies) |
| `build/` | `csterm-build`: the release images and their SHA256SUMS |
| `src/` | the program, in Z80 / R800 assembly (English comments) |
| `msg/` | the messages in English, Japanese, German and French, and their generator |
| `docs/BUILD-NOTE.md` | how it was built: sources, design, tests, history |
| `build.sh`, `FULL-IMAGES.sha256` | the build and the byte-for-byte check; the full images' sha256 |
| `LICENSE` | MIT |

This directory is a Cargo workspace of its own and builds as it stands. It never contains system ROMs, kanji ROM dumps, MSX-DOS, or BBS credentials of any kind.

## Keys

The keys follow the period's standard terminal (the MSX MODEM and RS-232C extended BASIC's
`CALL COMTERM`); CSTERM's own commands are on the unshifted function keys.

| Key | What |
|---|---|
| F1 | the help |
| F2 | dial: a number, RETURN (tells the modem the character set with AT*CS=UTF8<>SJIS for Shift-JIS or AT*CS=UTF8>CP437 for code page 437, by name, waits up to 2 s for its OK or ERROR, then sends ATDT and the number) |
| F3 | hang up (DTR off for half a second) |
| F4 | XMODEM receive (CRC or checksum, 128- or 1024-byte blocks) |
| F5 | the language: English, Deutsch, Français, 日本語 in turn |
| SHIFT+F1 | literal mode: control codes received are shown as ^ and a letter |
| SHIFT+F2 | local echo |
| SHIFT+F3 | printer echo (only with a printer that is ready) |
| SHIFT+F4 | upload: a file from drive A: by XMODEM, or in the MegaROM by ZMODEM too (as the receiver starts); the 32 KB form stops a ZMODEM receiver and says so |
| SHIFT+F5 | download (XMODEM, as F4) |
| CTRL+F1 | the character set: Shift-JIS / code page 437 (ANSI art) / PETSCII (a 40 x 25 Commodore screen in the C64's own font), shown in the key line; the display changes at once, the modem's conversion at the next dial |
| CTRL+F2 | what a received DEL does: ignored (the default) or a backspace; CSTERM says which |
| CTRL+F3 | disk capture on and off: what comes in goes to a file on drive A: (the key line shows D) |
| CTRL+F4 | the line's speed: 9600, 19200, 38400, 57600 bit/s (38400 and 57600 are beyond the 8251A's rated 19,200 bit/s; period drivers did the same; real cartridges may not reach it) |
| CTRL+SPACE | Japanese input through MSX-JE on / off (on a machine that has it, such as the FS-A1GT) |
| 実行 / 取消 | (FS-A1GT) confirm or cancel the dial's number or the XMODEM file name, as RETURN and ESC do |
| STOP | sends a BREAK (a quarter of a second) |
| CTRL+STOP | stops a dial or a transfer |
| ↑ ↓ → ← HOME INS | ESC [ A, B, C, D, H and ESC [ 2 ~ |

The bottom line is the key line: the character set, the flags (L literal, E echo, P printer) and
the labels of F1-F5; holding SHIFT or CTRL shows theirs. In hiragana mode a kana goes to the line as
full-width Shift-JIS (a following ﾞ or ﾟ makes it voiced); half-width katakana go as they are.
With MSX-JE on, the typed text is converted to kana and kanji in a window on the key line, and
what is committed goes to the line as Shift-JIS; F1-F5 are then MSX-JE's, SHIFT+F1-F5 stay the terminal's.
ZMODEM receive starts by itself when the far end starts sending. Every other key goes to the line.
The language follows the machine (Japanese on a Japanese MSX, else German or French by a German
or French keyboard, otherwise English); the messages are in `msg/messages.txt` (`python3 msg/gen.py`
writes `src/msg.inc` from it: German and French in code page 437, printed with composed accents). Without an RS-232C
cartridge CSTERM says so.

Generated tables (each script writes its `src/*.inc`; run from `tools/csterm`):
`msg/gen_kanji.py` (the full-width characters CSTERM draws itself, with `msg/symbols12.py`),
`msg/gen_cp437.py` (code page 437's upper half), `msg/gen_crc32.py` (ZMODEM's CRC-32),
`msg/gen_n8.py` (the kanji narrowing table).

What CSTERM shows is also kept in a character grid in RAM, for checks from outside:
`docs/GRID.md`.

## The two forms

| Form | What |
|---|---|
| 32 KB cartridge (4000h-BFFFh) | everything but ZMODEM send (XMODEM send stays); a ZMODEM receiver is stopped and told so |
| 128 KB ASCII16 MegaROM | the core in bank 0 (4000h-7FFFh), the other banks through the window at 8000h-BFFFh; ZMODEM send and the 16 KB ZMODEM window are here only |

The PETSCII mode, where built in, keeps the C64 font in bank 2 of the MegaROM and after the program in the 32 KB
form. The same sources (and font) always give the same bytes.

## The assembler

`asm/` assembles the language of the collection's first Z80 assembler (written in TypeScript,
version of 2026-11) unchanged, plus five extensions: `CPU R800` (MULUB, MULUW), `MACRO`/`ENDM`,
`REPT`/`ENDR`, `BANK n` with `BANK(label)` for MegaROMs, and `-D` symbols. See the comment at the top
of `asm/src/lib.rs` for the language.

```
z80asm in.asm -o out.bin [-l out.lst] [-s out.sym] [-D NAME=value ...]
```

`asm/xcheck/xcheck.sh` checks that both implementations give the same bytes and symbols on a shared
corpus (every documented instruction form, every directive), and that the output matches
`asm/xcheck/expected.sha256`.

## Licence

MIT, see [LICENSE](LICENSE); the documents in `docs/` are CC BY 4.0. See [NOTICE](NOTICE) for the C64 character
ROM, which is never part of this repository.

## Provenance

See [PROVENANCE](PROVENANCE).
