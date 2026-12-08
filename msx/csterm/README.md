# CSTERM

The project's terminal program for the MSX: MSX1 to the turbo R, at its fullest on the turbo R.
It speaks ANSI-BBS and VT100/VT102, shows Shift-JIS with kanji from the machine's own kanji ROM,
transfers files by XMODEM, YMODEM and ZMODEM, and talks through the standard MSX RS-232C cartridge
(its extended BIOS, MSX-Datapack Vol. 2 part 7). Its menus speak English, Japanese, German and French.

Status: **in development**. Working now on the turbo R: the escape and Shift-JIS core with kanji from the
machine's kanji ROM and its own JIS row-8 box drawing, the line through the standard RS-232C extended
BIOS, ZMODEM and XMODEM receive, both cartridge forms.

## The tree

| Path | What |
|---|---|
| `asm/` | `z80asm`, the Z80 / R800 assembler the program is built with (Rust, no dependencies) |
| `build/` | `csterm-build`: the release images and their SHA256SUMS |
| `src/` | the program, in Z80 / R800 assembly (English comments) |
| `msg/` | the messages in English, Japanese, German and French, and their generator |
| `docs/BUILD-NOTE.md` | how it was built: sources, design, tests, history (draft) |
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

## Building

```
cargo run -p csterm-build -- out FONT    # out/CSTERM.ROM, out/CSTERMMG.ROM, out/SHA256SUMS
cargo test                          # the assembler's and the builder's tests
```

| Image | What |
|---|---|
| `CSTERM.ROM` | the 32 KB cartridge (4000h-BFFFh): everything but ZMODEM send (XMODEM send stays), 55 bytes left |
| `CSTERMMG.ROM` | the 128 KB ASCII16 MegaROM: the core in bank 0 (4000h-7FFFh), the other banks through the window at 8000h-BFFFh; ZMODEM send and the 16 KB ZMODEM window are here only |

Both carry PETSCII with the font of the Commodore 64's character ROM 901225-01 (project decision
5 Dec 2026: the C64 character ROM font is used in the public CSTERM builds). No ROM image is part of
this source: `FONT` is that ROM's file or its media pack's folder (`c64.rom.characters-901225-01`);
without it csterm-build searches the folders of `CSTERM_FONT_PATH`. The file is used only when its sha256
is fd0d53b8480e86163ac98998976c72cc58d5dd8eb824ed7b829774e74213b420.

Both start once the MSX has set up every cartridge (the H.STKE hook), so an RS-232C cartridge in
any slot is ready. The same sources and font always give the same bytes.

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

MIT, see [LICENSE](LICENSE).
