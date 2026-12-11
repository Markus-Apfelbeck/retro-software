# Changelog

## 10 Dec 2026: imported into retro-software (1.0.1)

- The application, the core, the test vectors with their recorded transcript, the installer and the icon's
  generator, as of version 1.0.1.
- The prebuilt bundle `next/images/HP41CV-1.0.1.tar` (m68k), built twice in the guest with equal executables.
  It holds no ROM. No 16-byte run of the ROM images in `ROMs/README.md` occurs in it, in any of these forms:
  the files as stored, their MOD pages unpacked to 16-bit words in either byte order, and single pages in either
  byte order. Runs with fewer than six distinct byte values, such as blank fill, were left out of the comparison.
  The guest's self-test transcript equals `tests/vectors41.expected.txt`. `tools/mktar.py` packs the archive.
- `check.sh`: the icon, a strict C89 build of the core and the bundle's sha256 checked on any host; the test
  vectors as well, given the user's ROM images.

## 18 Nov 2026: 1.0.1

- The printer prints its characters as the 82143A Owner's Handbook's table shows them: code 94 is the up arrow
  (PRP lists `X↑2`), codes 1 to 31 one code each, and the glyphs of codes 0, 1, 3, 10, 13, 29 and 94 redrawn.

## 6 Nov 2026: 1.0

- The first version: the face, the keys, the LCD, the menus, the printer and its paper, cards, BEEP, the
  preferences, continuous memory and the icon, installed on the NeXT exhibit's OPENSTEP 4.2 Ultimate disk.
