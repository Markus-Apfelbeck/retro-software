# Changelog

## 10 Dec 2026: imported into retro-software (1.0.1)

- The application, the core, the test vectors with their recorded transcript, the installer and the icon's
  generator, as of version 1.0.1.
- The prebuilt bundle `next/images/HP41CV-1.0.1.tar` (m68k), built twice in the guest with equal executables.
  It holds no ROM: no 16-byte run of any of the ROM images in `ROMs/README.md` occurs in it, in any of the
  forms the app reads (MOD pages, 16-bit page words, both byte orders).
- `check.sh`: the icon, a strict C89 build of the core and the bundle's sha256 checked on any host; the test
  vectors as well, given the user's ROM images.

## 18 Nov 2026: 1.0.1

- The printer prints its characters as the 82143A Owner's Handbook's table shows them: code 94 is the up arrow
  (PRP lists `X↑2`), codes 1 to 31 one code each, and the glyphs of codes 0, 1, 3, 10, 13, 29 and 94 redrawn.

## 6 Nov 2026: 1.0

- The first version: the face, the keys, the LCD, the menus, the printer and its paper, cards, BEEP, the
  preferences, continuous memory and the icon, installed on the NeXT exhibit's OPENSTEP 4.2 Ultimate disk.
