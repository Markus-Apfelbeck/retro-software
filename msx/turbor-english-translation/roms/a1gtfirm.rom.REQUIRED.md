# `a1gtfirm.rom` is required, and not included

This placeholder stands for a ROM image that `msx/turbor-english-translation` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `a1gtfirm.rom` (also found as `FIRMWARE.ROM`) |
| Machine | Panasonic FS-A1GT (MSX turbo R, Japan, 1991) |
| Part | the 4 MB firmware ROM: MSX BASIC 4.1 (main ROM and sub-ROM), MSX-MUSIC, the disk ROM with the MSX-DOS 2 kernel, kanji BASIC, the opening ROM and Panasonic's built-in software (Japanese) |
| Needed for | the Japanese system ROMs that the English translation's byte patch for the FS-A1GT applies to |
| Required | yes |
| Size | 4 194 304 bytes |
| SHA-256 | `7eeacb763c39de7185b1ab8bbf9c625f1c5717444e20ea03d3ee2172dfeefe9f` |
| SHA-1 | `e779c338eb91a7dea3ff75f3fde76b8af22c4a3a` |

## Where it is catalogued

- MAME 0.276: machine `fsa1gt`, ROM `a1gtfirm.rom` (region `firmware`; MAME marks the dump BAD_DUMP)
- openMSX: the machine definition `Panasonic_FS-A1GT`, the first SHA-1 it lists for the firmware

## Its parts

| Part | Offset | Size (bytes) | SHA-256 | Catalogued as |
|---|---|---|---|---|
| the main ROM (MSX BASIC 4.1); ID bytes 2Bh and 2Ch both 00h: Japanese character set, year-month-day dates, 60 Hz, JIS keyboard | `0x050000` | 32768 | `e101bd0f95ab8b566dae60e699cf88d4e3db1f445a28ca195f34b1bf8c5627e8` | TOSEC (2022-07-10), MSX/TurboR/Firmware: `MSX System v4.1 + MSX BASIC (1990)(Microsoft)(TURBO-R GT)(US)[MSXTR.ROM]`; despite its "(US)", the same Japanese bytes |

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `a1gtfirm.rom`, or give its path in the environment variable `FSA1GT_FIRMWARE`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
