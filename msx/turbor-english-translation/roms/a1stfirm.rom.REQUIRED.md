# `a1stfirm.rom` is required, and not included

This placeholder stands for a ROM image that `msx/turbor-english-translation` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `a1stfirm.rom` (also found as `FIRMWARE.ROM`) |
| Machine | Panasonic FS-A1ST (MSX turbo R, Japan, 1990) |
| Part | the 4 MB firmware ROM: MSX BASIC 4.0 (main ROM and sub-ROM), MSX-MUSIC, the disk ROM with the MSX-DOS 2 kernel, kanji BASIC, the opening ROM and Panasonic's built-in software (Japanese) |
| Needed for | the Japanese system ROMs that the English translation's byte patch for the FS-A1ST applies to |
| Required | yes |
| Size | 4 194 304 bytes |
| SHA-256 | `9356be1f78e33383a7f9f8e788293f3fbe788d2ee228d00eaad8825b9e005691` |
| SHA-1 | `c212b11fda13f83dafed688c54d098e7e47ab225` |

## Where it is catalogued

- MAME 0.276: machine `fsa1st`, ROM `a1stfirm.rom` (region `firmware`; MAME marks the dump BAD_DUMP)
- openMSX: the machine definition `Panasonic_FS-A1ST`, the first SHA-1 it lists for the firmware

## Its parts

| Part | Offset | Size (bytes) | SHA-256 | Catalogued as |
|---|---|---|---|---|
| the main ROM (MSX BASIC 4.0); ID bytes 2Bh and 2Ch both 00h: Japanese character set, year-month-day dates, 60 Hz, JIS keyboard | `0x050000` | 32768 | `d25ec11a437aec55ccd763ca1bec83884456ed88b2c1ff0c4d67c8a54239576f` | TOSEC (2022-07-10), MSX/TurboR/Firmware: `MSX System v4.0 + MSX BASIC (1990)(Microsoft)(US)(TURBO-R ST)[MSXTR.ROM]`; despite its "(US)", the same Japanese bytes |

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `a1stfirm.rom`, or give its path in the environment variable `FSA1ST_FIRMWARE`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
