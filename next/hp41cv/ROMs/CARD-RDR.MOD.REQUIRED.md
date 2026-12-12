# `CARD-RDR.MOD` is required, and not included

This placeholder stands for a ROM image that `next/hp41cv` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `CARD-RDR.MOD` |
| Machine | Hewlett-Packard HP-41CV (1980) |
| Part | the ROM of the HP 82104A card reader, as a MOD file (a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words) |
| Needed for | cards (Card menu, Open and Save); the self-test |
| Required | yes |
| Size | 5 917 bytes |
| SHA-256 | `929449e9bba51a125eaae982afff23d6aedff5edd5f08936c20f80c3f9667a6f` |
| SHA-1 | `48f782055c537c430fb920bbfc4b35038a4b889e` |
| Identity | the copy the checks were recorded with; other good copies work as well |

## Where it is catalogued

- the HP-41 Archive of hp41.org (Warren Furlow), release 3B, section Standard Peripherals/82104A Card Reader: `CARD-RDR.MOD`

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `CARD-RDR.MOD`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
