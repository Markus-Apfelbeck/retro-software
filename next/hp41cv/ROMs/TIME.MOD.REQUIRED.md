# `TIME.MOD` is optional, and not included

This placeholder stands for a ROM image that `next/hp41cv` can use and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `TIME.MOD` |
| Machine | Hewlett-Packard HP-41CV (1980) |
| Part | the ROM of the HP 82182A Time Module, as a MOD file (a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words) |
| Needed for | the Time Module's functions |
| Required | no, optional; without it: the app runs without the Time Module |
| Size | 5 917 bytes |
| SHA-256 | `fb05def52a3e042a74d786ab2f3ed4c1edbaa343b7329108853e25ae92a545df` |
| SHA-1 | `25d0feba2b8288593368764ec4466d8d03606690` |
| Identity | the copy the checks were recorded with; other good copies work as well |

## Where it is catalogued

- the HP-41 Archive of hp41.org (Warren Furlow), release 3B, section Standard Peripherals/82182A Time Module: `TIME.MOD`

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `TIME.MOD`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
