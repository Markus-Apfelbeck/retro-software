<!-- The journal of the translation, kept in the CalcSim repository (msx-rust/translation/TRANSLATION.md) and copied here with each patch; paths without a repository name are the CalcSim repository's. -->

# An English turbo R: the project's translation of the Panasonic firmware

A journal, kept as the work goes, for the build note and the article (calcsim #4041). Newest entries last. Offsets are
into the 4 MiB firmware images of the packs `msx.rom.fsa1st` (sha256 `9356be1f…5691`) and `msx.rom.fsa1gt`
(`7eeacb76…fe9f`); CPU addresses are the ones the code runs at. Every number was measured on those bytes; the tools are
named where they are used.

## Why there is no English turbo R to begin with

Panasonic sold the FS-A1ST (1990) and the FS-A1GT (1991) in Japan only; no export model was ever made. The TOSEC set
of 10 July 2022 (`MSX/TurboR/Firmware`) does carry two system ROMs tagged "(US)", and the project first meant to
offer them as a community translation. They turned out to be nothing of the kind.

## 12 Dec 2026: the TOSEC "(US)" ROMs are the Japanese ones

The two 32 KiB images `MSX System v4.0 + MSX BASIC (1990)(Microsoft)(US)(TURBO-R ST)[MSXTR.ROM]` and
`MSX System v4.1 + MSX BASIC (1990)(Microsoft)(TURBO-R GT)(US)[MSXTR.ROM]` are byte for byte the main ROMs inside
the Japanese firmware images, at 0x050000-0x057FFF (equal sha256, `d25ec11a…` and `e101bd0f…`). The set's other parts
lie verbatim in the same images:

| TOSEC part            | Where it lies in the Japanese image                     |
|-----------------------|---------------------------------------------------------|
| MSXTREXT (ST, GT)     | 0x070000, identical                                     |
| TRKANJI               | 0x074000, identical                                     |
| FMBIOS v1.3 (ST, GT)  | 0x07C000, identical                                     |
| MSXDOS23 v2.31        | 0x060000, 28 bytes differ from the GT's (not text)      |
| GT2MB                 | the GT's first 2 MiB, except the pages 0x100000-0x13FFFF and 0x180000-0x19FFFF, erased (0xFF) in the factory image and here holding a user's data ("SRAMdisk by JS"): a dump of a used machine's flash |

Both main ROMs carry 00h in their ID bytes 002BH and 002CH, the Japanese setting. No dumper or translator note comes
with the set, and a search of the MSX community's sites and the emulator wikis found English patches for turbo R
games but no translated firmware. "(US)" is a label and nothing more. The measurement is on calcsim #4041.

The project therefore decided (12 Dec 2026, option 3) to make an English turbo R of its own: a documented patch over
the unchanged Japanese ROM layer, the patch being the project's own work.

## 12 Dec 2026: what the ID bytes 002BH and 002CH actually control (Phase A)

The MSX standard puts two ID bytes in the main ROM's header (ASCII, MSX Technical Data Book, the BIOS entry table):

- **002BH**: bits 0-3 character set (0 Japanese, 1 international, 2 Korean), bits 4-6 date format (0 Y-M-D,
  1 M-D-Y, 2 D-M-Y), bit 7 the interrupt rate (0 60 Hz, 1 50 Hz);
- **002CH**: bits 0-3 keyboard (0 Japanese, 1 international, 2 French, 3 UK, 4 German).

The standard says what the bytes declare. What a turbo R does with them is a question for its code, so every
reference to them in both images was found (byte patterns of `LD A,(002BH)`, `LD HL,002BH` and the like) and the
code around each one listed with the museum's own Z80 decoder (`components/file-preview/src/z80.ts`, written from
Zilog's UM0080, document UM008003-1202):

| Where (image offset) | Reader                         | What it does with the byte |
|----------------------|--------------------------------|----------------------------|
| —                    | main ROM (BIOS, BASIC)         | **never reads either byte** |
| 0x0609A5, 0x06D8C4   | disk ROM / MSX-DOS 2 kernel    | 002BH bits 4-6, the date format, into 0F30EH (DATE, TIME, DIR) |
| 0x06411D             | MSX-DOS 2 kernel               | 002BH bit 7: 6 (60 Hz) or 5 (50 Hz) into its timers 0F2B8H/0F2BAH |
| 0x06418C             | MSX-DOS 2 kernel               | 002BH bits 0-3, the character set, into 0F41FH (two-byte kanji codes or not) |
| 0x07EB17             | FM BIOS (MSX-MUSIC)            | 002BH bit 7 through RDSLT, the tempo base for 50 or 60 Hz |

The main ROM, then, is built for Japan in its code, not by its ID bytes:

- **One font, Japanese.** CGTABL (0004H) points to 1BBFH, and the image holds no other copy of the 2 KiB table (the
  A-Z glyphs searched across all 4 MiB: one hit). 5CH is the yen sign, 80H-87H are the card suits and the like,
  A1H-DFH the half-width kana. The international set's accented letters (80H Ç, 81H ü, …) are not in the firmware.
- **Only JIS keyboard tables.** The key decoder's table at main ROM 0DE3H reads `-^\@[;:],./`, the JIS row; the
  international `-=\[];'` row is nowhere in the main ROM.
- **BASIC is already English.** Its messages (`Syntax error` at 0x053D87, the banner `MSX BASIC ` … `Copyright 1990 by
  Microsoft` … ` Bytes free` at 0x057EF0, Disk BASIC's at 0x06013A) are Microsoft's English, as on every MSX. With
  the built-in software switch off (the exhibit's default, `a1-switch: basic`) the Japanese turbo R starts in English
  BASIC already; the Japanese a visitor meets comes from A1 Cockpit (switch on) and from programs that read 002BH.

**Who reads 002BH and why that matters for #4041.** CalcSim Chess MSX picks its language at start from the ID bytes
(retro-software msx/chess `ui/src/init.asm`: 002CH = 4 German, then 002BH bits 0-3 = 0 Japanese, otherwise English).
On the turbo R's 00h it starts in Japanese. That is the issue's whole cause: the firmware's text is not involved.

**What the patch can honestly change in Phase A**, following the rule that a setting is declared only where the ROM
backs it:

- **Date format, 002BH bits 4-6: M-D-Y (1).** Only MSX-DOS 2 and Disk BASIC read it (into 0F30EH), as the standard
  defines the field. US-correct, and nothing in the ROM contradicts it.
- **Interrupt rate, bit 7: unchanged (60 Hz).** The US is NTSC as Japan is; the V9958 and the FM BIOS stay at 60 Hz.
- **Keyboard, 002CH: unchanged (0, Japanese).** The decoder is JIS-only and the machine's keys are JIS keys; declaring
  "international" would make programs map keys that are not there.
- **Character set, 002BH bits 0-3: the open question.** The font is Japanese, so by the rule the nibble stays 0. But
  0 is exactly what makes programs (CalcSim Chess among them) choose Japanese, and what MSX-DOS 2 keeps in 0F41FH
  (by our reading, its switch for two-byte kanji codes; not yet traced further). Setting 1 without a font would show kana and card suits where software
  expects Ç, ü and é. A consistent English machine needs the international font as well (see the Phase A report).

## 12 Dec 2026: the decision, and the patch

The project chose (owner questionnaire, 12 Dec 2026) the consistent machine: character set 1 **with** the
international font, the font taken from a second base ROM, the Toshiba HX-10's main ROM (pack `msx.rom.hx10`,
international set, its CGTABL at 1BBFH like the turbo R's). The patch may carry no ROM byte, so it does not contain
the font: it copies it from the builder's own HX-10 file when it is applied. Dates M-D-Y, 60 Hz and the Japanese
keyboard byte as above.

**Until Phase B,** A1 Cockpit's and the other built-in programs' half-width kana show as the international set's
accented letters and symbols (A1H-DFH in the international font), because the patch replaces the one font both sets
share. Kanji screens are untouched: they draw from the kanji ROM.

**The format, rompatch/1** (`turbor-english.rompatch`, read and applied by `rml/tools/rompatch.mjs`): a table of
lines a person can check against a disassembly. It pins every base by size and SHA-256, names the old bytes before
each `set`, the SHA-256 of the region each `copy` overwrites, and the SHA-256 of each result. IPS was set aside: it
cannot say "copy from another file" and checks nothing. RML already has the frame for it, derived media (RML-FORMAT
§4: `derived: { base, patch, patch-format }`, the "proprietary base" case); this patch has two bases.

The whole Phase A patch is two lines:

```
set    05002B 00 -> 11       ; ID byte 002BH: international character set, M-D-Y dates, 60 Hz
copy   051BBF intl:1BBF 800 was 3a0ac3ec…5000   ; the font, 2 KiB
```

Applied to the FS-A1ST image (sha256 `9356be1f…5691`) it gives `af8b76e9…19c9`; to the FS-A1GT image
(`7eeacb76…fe9f`) `49e49f64…114d`. The unit test (`src/test/translation.test.ts`) checks that every changed byte is
the ID byte or the 2 KiB font, and nothing else.

**No check in the firmware objects.** The main ROM has no checksum over itself that the start tests: the patched
FS-A1GT, booted headless on the module with the switch off, reaches the same screen as the Japanese one, now in the
HX-10's letter shapes:

```
MSX BASIC version 4.1
Copyright 1990 by Microsoft
25271 Bytes free
Disk BASIC version 2.01
Ok
```

**In the exhibit** the English models are `fsa1stus` and `fsa1gtus`, "Panasonic FS-A1ST (US, CalcSim translation)"
and "… FS-A1GT …". They are the Japanese machines (`variant-of: fsa1st`, a small RSL addition for "the same hardware
on other firmware": the keyboard definition is looked up under the Japanese model), and the module runs them as such
(`msx-fsa1st`, `msx-fsa1gt`). The host fetches the Japanese image and the HX-10 ROM exactly as for any model (each
checked against its pin, from the media service or the visitor's own files) and makes the English image in memory at
each start (`src/translation/english.ts`). The Japanese models stay the default.

## 12 Dec 2026: the first English start in a browser

On a LAN preview the FS-A1GT (US) and FS-A1ST (US) boot a CalcSim Chess MSX disk: the 2026.1 program files, with the
engine built from the Xaver branch at 58421cfa. The disk goes in drive A, the machine resets, and **no key is
pressed**. The program's title waits its twelve seconds for a language key, then opens the game in English: Game,
Level, Side, Move, View, Language, Sound, Help, and "Your move". On the Japanese firmware the same disk opens in
Japanese unless 1 is pressed (calcsim #4041). After F1 the computer answers 1.e4 with c5 from its book. Chromium
and WebKit both, no page error.

**A finding on the way, not the patch's:** both the Japanese and the English turbo R boot this disk into Disk BASIC 1.0
on the Z80 (turbo lamp dark), where without a disk they start Disk BASIC 2.01 on the R800. The firmware takes its
MSX-DOS 1 path for this disk, and the program keeps the processor GETCPU reports. Measured headless on the module and
filed as calcsim #4043; the fix belongs to the chess program (CHGCPU at its start).

**The font, measured on the machine.** BASIC can read its own character set back from video RAM. The Japanese turbo R
starts BASIC in SCREEN 1 at 29 columns. After `SCREEN 0:WIDTH 40`, character 5CH's eight rows at BASE(2) + 736 read
`136 80 32 112 32 112 32 0` on the Japanese firmware, the yen sign, and `0 0 128 64 32 16 8 0` on the English one, the
backslash. The BIOS copies its font from CGTABL into the pattern table, so the copied font is the one on the screen.

## 12 Dec 2026: one patch, two repositories, three tools

- **The patch's place.** The patch lives in the CalcSim repository (here) and in the public `retro-software`
  repository (`msx/turbor-english-translation/`). In retro-software, `build.sh` checks the user's three ROMs with
  `tools/rom-check` before it applies the patch.
- **One applier per repository, the same bytes.** `rml/tools/rompatch.mjs` serves the exhibit and the media library's
  builder (RML's derived media, patch format `rompatch-1`); `rompatch.py` is its Python port in retro-software. Both
  give `af8b76e9…19c9` and `49e49f64…114d`.
- **A bug the builder caught.** Under Node the first applier wrote through to its base: `Buffer.slice` is a view, not
  a copy. The RML builder found it: the applier then hashed its own changed base, found no `result` line for it, and refused. The applier now copies with
  `new Uint8Array(source)`, and a test holds a Buffer base unchanged.
