# `PRINTER.MOD` is required, and not included

This placeholder stands for a ROM image that `next/hp41cv` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `PRINTER.MOD` |
| Machine | Hewlett-Packard HP-41CV (1980) |
| Part | the ROM of the HP 82143A thermal printer, as a MOD file (a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words) |
| Needed for | the printer window (PRP, PRX and the other printer functions); the self-test |
| Required | yes |
| Size | 5 917 bytes |
| SHA-256 | `cffe480a2723e4a2125cd7631e3c63398da6cc42562a5d907091c80515b74fd0` |
| SHA-1 | `f1687aa5b3ed088712fb326f6577b80f58128a0c` |
| Identity | the copy the checks were recorded with; other good copies work as well |

## Where it is catalogued

- the HP-41 Archive of hp41.org (Warren Furlow), release 3B, section Standard Peripherals/82143A Thermal Printer: `PRINTER.MOD`

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `PRINTER.MOD`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
