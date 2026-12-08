# Changelog

## 8 Dec 2026: imported into retro-software

- The program as of 7 Dec 2026: both cartridge forms, Shift-JIS with kanji, code page 437, PETSCII (with the C64
  font, supplied at build time), MSX-JE input, XMODEM and ZMODEM to and from drive A:, the 16 KB ZMODEM window in
  the MegaROM, disk capture, line speeds 9600-57600.
- `csterm-build --no-petscii`: the published images, without the PETSCII mode, so with no ROM content.
- `build.sh`: tests, the assembler cross-check, both images byte for byte, the generated tables, and with
  `C64_CHARGEN` the full images against `FULL-IMAGES.sha256`.
