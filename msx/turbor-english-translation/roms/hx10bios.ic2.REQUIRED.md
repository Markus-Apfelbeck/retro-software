# `hx10bios.ic2` is required, and not included

This placeholder stands for a ROM image that `msx/turbor-english-translation` needs and that this repository does not contain: the ROM is part of the machine, and its copyright belongs to the machine's maker.

| | |
|---|---|
| File name | `hx10bios.ic2` |
| Machine | Toshiba HX-10 (MSX, Europe, 1984) |
| Part | the 32 KB main ROM: the MSX BIOS and MSX BASIC version 1.0 by Microsoft, the international version |
| Needed for | the international character set the English translation copies over the turbo R's Japanese one (the patch's base `intl`); nothing else of it is used |
| Required | yes |
| Size | 32 768 bytes |
| SHA-256 | `bbc474afbf3a0a9f8f3ed7ed59a86fa526c3a21487ffa211636c4082a9e61bd5` |
| SHA-1 | `4dad9de7c28b452351cc12910849b51bd9a37ab3` |

## Where it is catalogued

- MAME 0.276: machine `hx10` (HX-10AA, Europe), ROM `hx10bios.ic2` (good dump)

## Its parts

| Part | Offset | Size (bytes) | SHA-256 | Catalogued as |
|---|---|---|---|---|
| the international character set (CGTABL 1BBFh: 256 characters of 8 bytes), the part the patch copies | `0x001BBF` | 2048 | `e5fe24e2acf5411b22994dff252b4fceb62cdfcd32fea2d70be501eb85784e3a` | the MSX standard's international character set, as Toshiba's European HX-10 has it |

## How to supply it

Obtain it from your own hardware or from a source you are entitled to use. Put it in this folder as `hx10bios.ic2`, or give its path in the environment variable `HX10_MAIN_ROM`. The build checks its size and SHA-256 with `tools/rom-check` before using it, and names the file it expected when it is missing or different. Git ignores every file in this folder but the manifest and the placeholders, so the ROM cannot be committed by mistake.

---

*Written by `tools/rom-check/rom_check.py placeholders --write` from `manifest.json`; edit the manifest, not this file.*
