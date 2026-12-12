# turbo R English translation

The MSX turbo R was sold only in Japan. Its two models, Panasonic's FS-A1ST (1990) and FS-A1GT (1991), start in
Japanese and stay there: the character set, the date order, the keyboard layout and the built-in software are
Japanese, and no export version was ever made. This folder will hold the project's own English translation of
their system ROMs.

The translation is published as a **byte patch** against the Japanese ROMs, never as a ROM. The user applies it to
the firmware image of their own machine (or one they are entitled to use), and `build.sh` refuses to apply it to any
bytes but the ones it was made against.

## Status

Reserved on 12 December 2026 (project decision). `patches/` is empty; the translation is in progress.

What is known before the first patch, from the project's measurement of 12 December 2026:

- The firmware images that the TOSEC catalogue lists for the turbo R as "(US)" are, byte for byte, the Japanese main
  ROMs of the FS-A1ST and the FS-A1GT. Their ID bytes (2Bh and 2Ch in the main ROM, both 00h) declare the Japanese
  character set, year-month-day dates, 60 Hz and the JIS keyboard. The "(US)" is a label, not a translation.
- The catalogue's sub-ROMs, kanji BASIC and MSX-MUSIC lie unchanged inside the Japanese firmware images as well;
  its MSX-DOS kernels are other revisions, not translations. A search of the MSX community's and the emulators'
  documentation found no English turbo R firmware either.

So there is nothing to restore: the English turbo R has to be written.

## The ROMs it needs

Both are required, and neither is in this repository. `roms/` holds a placeholder for each, with its size, SHA-256
and SHA-1 and the catalogue entries under which the dump is known; `roms/manifest.json` holds the same for the
build.

| File | Machine | Placeholder |
|---|---|---|
| `a1stfirm.rom` (4 MB) | Panasonic FS-A1ST | [`roms/a1stfirm.rom.REQUIRED.md`](roms/a1stfirm.rom.REQUIRED.md) |
| `a1gtfirm.rom` (4 MB) | Panasonic FS-A1GT | [`roms/a1gtfirm.rom.REQUIRED.md`](roms/a1gtfirm.rom.REQUIRED.md) |

Obtain them from your own hardware or from a source you are entitled to use. Put them in `roms/` under those names,
or give their paths in `FSA1ST_FIRMWARE` and `FSA1GT_FIRMWARE`.

## Build it

```
sh msx/turbor-english-translation/build.sh
```

Python 3 (standard library). The script verifies both firmware images with `tools/rom-check` (size and SHA-256)
and says which file it expected when one is missing or different. It then applies the patches in `patches/`; while
there are none, it stops after the check.

## The rules for the patches

- A patch holds the project's bytes (the English text, the code changed around it) and the offsets where they go,
  and no run of the original ROM beyond what is needed to locate a change.
- It is made against the exact images that `roms/manifest.json` names, and it is applied only to those.
- Its format is chosen with the first patch and documented here, with the tool that applies it.

## Licence

The patches, the scripts and this folder's documents are the project's own work: the code MIT (`LICENSE`), the
documents CC BY 4.0. The firmware the patches apply to is Panasonic's, Microsoft's and ASCII's, and is not part of
this repository.
