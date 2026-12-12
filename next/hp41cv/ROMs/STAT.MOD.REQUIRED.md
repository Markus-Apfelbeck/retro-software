# `STAT.MOD` is optional, and not included

This placeholder stands for a ROM image that `next/hp41cv` can use and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `STAT.MOD` |
| Machine | Hewlett-Packard HP-41CV (1980) |
| Part | the Stat Pac application module, as a MOD file (a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words) |
| Needed for | the Stat Pac's functions |
| Required | no, optional; without it: the app runs without the Stat Pac |
| Size | 5 917 bytes |
| SHA-256 | `086cb69834beac663cc994aa2fe327c4214eb6a8666917e812f7c1a8b59c860c` |
| SHA-1 | `08e4798deada1562b193a0d9cebc68889e60cf08` |
| Identity | the copy the checks were recorded with; other good copies work as well |

## Where it is catalogued

- the HP-41 Archive of hp41.org (Warren Furlow), release 3B, section HP Application Pacs/Stat Pac: `STAT.MOD`

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `STAT.MOD`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
