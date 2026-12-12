# turbo R English translation

The MSX turbo R was sold only in Japan. Its two models, Panasonic's FS-A1ST (1990) and FS-A1GT (1991), start in
Japanese and stay there: the character set, the date order, the keyboard layout and the built-in software are
Japanese, and no export version was ever made. This folder holds the project's own English translation of their
system ROMs.

The translation is published as a **byte patch** against the Japanese ROMs, never as a ROM. The user applies it to
the firmware image of their own machine (or one they are entitled to use), and `build.sh` refuses to apply it to any
bytes but the ones it was made against.

## Status

**Phase A, 12 December 2026:** the English machine. The patch makes two changes to each firmware image:

| Image offset | What | Japanese | English |
|---|---|---|---|
| `05002Bh` (main ROM `002BH`) | the ID byte: character set, date order, interrupt rate | `00h`: Japanese, year-month-day, 60 Hz | `11h`: international, month-day-year, 60 Hz |
| `051BBFh`, 2 KB (main ROM `1BBFH`, CGTABL) | the character set | the Japanese set (yen sign, kana) | the international set, copied from your Toshiba HX-10 ROM |

The keyboard byte `002CH` stays Japanese: the key decoder's tables and the machine's keys are JIS. Programs that read
the ID byte now take the machine for an English one: CalcSim Chess MSX starts in English without being asked. MSX
BASIC was always English. **Phase B**, still to come, translates the built-in software (A1 Cockpit and the menus).
Until then their half-width kana show as letters and symbols of the international set.

What was known before the first patch, from the project's measurement of 12 December 2026:

- The firmware images that the TOSEC catalogue lists for the turbo R as "(US)" are, byte for byte, the Japanese main
  ROMs of the FS-A1ST and the FS-A1GT. Their ID bytes (2Bh and 2Ch in the main ROM, both 00h) declare the Japanese
  character set, year-month-day dates, 60 Hz and the JIS keyboard. The "(US)" is a label, not a translation.
- The catalogue's sub-ROMs, kanji BASIC and MSX-MUSIC lie unchanged inside the Japanese firmware images as well;
  its MSX-DOS kernels are other revisions, not translations. A search of the MSX community's and the emulators'
  documentation found no English turbo R firmware either.
- The firmware holds one font, the Japanese one, so the international character set has to come from another
  machine's ROM. The HX-10's has the same layout at the same address.

So there was nothing to restore: the English turbo R had to be written. [`TRANSLATION.md`](TRANSLATION.md) is the
journal of how, step by step, with every measurement.

## The ROMs it needs

All three are required, and none is in this repository. `roms/` holds a placeholder for each, with its size, SHA-256
and SHA-1 and the catalogue entries under which the dump is known; `roms/manifest.json` holds the same for the
build.

| File | Machine | What the build does with it | Placeholder |
|---|---|---|---|
| `a1stfirm.rom` (4 MB) | Panasonic FS-A1ST | patches it | [`roms/a1stfirm.rom.REQUIRED.md`](roms/a1stfirm.rom.REQUIRED.md) |
| `a1gtfirm.rom` (4 MB) | Panasonic FS-A1GT | patches it | [`roms/a1gtfirm.rom.REQUIRED.md`](roms/a1gtfirm.rom.REQUIRED.md) |
| `hx10bios.ic2` (32 KB) | Toshiba HX-10 | reads its international character set | [`roms/hx10bios.ic2.REQUIRED.md`](roms/hx10bios.ic2.REQUIRED.md) |

Obtain them from your own hardware or from a source you are entitled to use. Put them in `roms/` under those names,
or give their paths in `FSA1ST_FIRMWARE`, `FSA1GT_FIRMWARE` and `HX10_MAIN_ROM`.

## Build it

```
sh msx/turbor-english-translation/build.sh
```

Python 3 (standard library). The script verifies all three ROMs with `tools/rom-check` (size and SHA-256) and says
which file it expected when one is missing or different. It then applies the patch to each firmware image and writes
`out/a1stfirm-en.rom` and `out/a1gtfirm-en.rom`, each checked against the SHA-256 the patch pins for it. Git ignores
`out/`.

## The patch

`patches/turbor-english.rompatch` is the patch, a table to read beside a disassembly (format rompatch/1, described at
its top). Its two working lines are:

```
set    05002B 00 -> 11       ; ID byte 002BH: international character set, M-D-Y dates, 60 Hz
copy   051BBF intl:1BBF 800 was 3a0ac3ec…   ; the font, 2 KiB
```

- **What it holds.** It pins every input by size and SHA-256 and checks the old bytes before each `set`. Before each
  `copy` it checks the SHA-256 of the region being replaced. It pins each result. It holds no byte of any ROM: the font
  comes from your HX-10 file when the patch is applied.
- **The compiled form.** `patches/turbor-english.json` is the same patch as JSON (`rompatch.py compile`), for a program
  that would rather not read the table. The tests keep it equal to the table.
- **Why not IPS.** IPS cannot copy from a second file and checks nothing.
- **The tools.** `rompatch.py` applies the patch. It is a port of the applier the CalcSim exhibit uses, and gives the
  same bytes.

`python3 -m unittest discover -s msx/turbor-english-translation` runs its tests, on stand-in images.

## The rules for the patches

- A patch holds the project's bytes (the English text, the code changed around it) and the offsets where they go,
  and no run of the original ROM beyond what is needed to locate a change. Phase A's holds one old byte (00h, the
  checked value of the ID byte) and hashes, nothing more.
- It is made against the exact images that `roms/manifest.json` names, and it is applied only to those.
- Its format is rompatch/1 (above), applied by `rompatch.py`.

## Licence

The patches, the scripts and this folder's documents are the project's own work: the code MIT (`LICENSE`), the
documents CC BY 4.0. The firmware the patches apply to is Panasonic's, Microsoft's and ASCII's, and the character set they read is
Toshiba's and Microsoft's; none of it is part of this repository.
