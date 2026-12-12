# `NUT-CV.MOD` is required, and not included

This placeholder stands for a ROM image that `next/hp41cv` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `NUT-CV.MOD` |
| Machine | Hewlett-Packard HP-41CV (1980) |
| Part | the HP-41CV system ROMs, pages 0 to 2 (the Nut operating system, the HP-41CV's firmware of 1980), as a MOD file (a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words) |
| Needed for | the calculator itself; the test vectors |
| Required | yes |
| Size | 16 293 bytes |
| SHA-256 | `962c2fe1dd048846825dcd74adcc3a17d0a5a8d6581e92d175dca0dbeda6d154` |
| SHA-1 | `dfb0aaae041bc1ffe88ec3836d522bfc141ca4cd` |
| Identity | the copy the checks were recorded with; other good copies work as well |

## Where it is catalogued

- the HP-41 Archive of hp41.org (Warren Furlow), release 3B, section Standard Peripherals/Nut Operating System: `NUT-CV.MOD`

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `NUT-CV.MOD`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

## Note

Instead of `NUT-CV.MOD`, the three system pages may be given as single ROM pages, `page0.rom` to `page2.rom` (8192 bytes each: 4096 16-bit big-endian words), and the printer's page as `page6.rom`; the app reads both forms (README.md in this folder). The test vectors' transcript was recorded with the MOD files listed here.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
