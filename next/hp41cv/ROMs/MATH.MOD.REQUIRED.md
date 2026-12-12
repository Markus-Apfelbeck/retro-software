# `MATH.MOD` is required, and not included

This placeholder stands for a ROM image that `next/hp41cv` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `MATH.MOD` |
| Machine | Hewlett-Packard HP-41CV (1980) |
| Part | the Math Pac application module, as a MOD file (a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words) |
| Needed for | the Math Pac's functions; the self-test |
| Required | yes |
| Size | 5 917 bytes |
| SHA-256 | `2f8394336e3f278176b5acb9ba63a4be57d83ff5618061ddd065b32eab4751fc` |
| SHA-1 | `4b8bcb0c2d773415efa99531d3890750c52fadbd` |
| Identity | the copy the checks were recorded with; other good copies work as well |

## Where it is catalogued

- the HP-41 Archive of hp41.org (Warren Furlow), release 3B, section HP Application Pacs/Math Pac: `MATH.MOD`

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `MATH.MOD`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
