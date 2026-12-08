# Poly-88 Speaks

Type English and the Votrax SC-01 on PAiA's SS-100 speech synthesizer says it, each word on the screen as it is
spoken. Two voices on the same chip: the 1976 rules (NRL Report 7948, as published) and the project's 2026 rules
(a dictionary, numbers in words, stress, the vowels' timing variants, inflection and pauses). New 8080 machine code
of 2026 for the PolyMorphic Poly-88 and the System 8813. Formerly "Poly Speaks"; the program's title line still
says POLY SPEAKS in this version. The same engine speaks on the Altair 8800 (`../../altair/altair-speaks`).

## Run it

**Needs:** PAiA's SS-100 with its data port at 30H and its parameter port at 31H, its interrupt on VI6 (which the
Poly-88's encoder makes RST 1). The Poly-88 with Monitor 4.0 and 32 KB (the program is 17,124 bytes at 2000H, plus
its buffers), or the System 8813 with Exec and an Exec system disk in drive 1.

**In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.poly-speaks&do=start)
opens the Poly-88 with the SS-100 attached and 32 KB, loads the tape and starts it; or the Library's *Poly-88
Speaks* and *Run* (on the System 8813 model *Run* boots Exec 96 and starts the disk). Browsers keep the sound off
until the page is touched once. By hand on the Poly-88: Machine › Hardware add-ons, attach the PAiA SS-100; memory
32 KB; insert `poly-speaks-1.2.0.cas`; at the Monitor type `PSPEAKS` RETURN. On the 8813: attach the SS-100, the
Exec system disk in drive 1, `poly-speaks-1.2.0.dsk` in drive 2, and at Exec's `$` type `<2>Speaks` RETURN.

**On the real machine:**
- **Cassette:** play `poly-speaks-1.2.0.wav` (Polyphase, 2400 baud) into the cassette interface; at the Monitor
  4.0 type `P` `SPEAKS` RETURN. The comment record `POLY SPEAKS (2026)` is echoed; the program loads at 2000H and
  starts by itself.
- **Disk (System 8813):** write `poly-speaks-1.2.0.dsk` (89,600 bytes, single density, track by track; disk name
  `SPEAKS26`) to a disk; under Exec, with it in drive 2, type `<2>Speaks` RETURN (`Speaks.GO` at 3200H).

**What it shows:** `* POLY SPEAKS *  PAiA's SS-100 and the SC-01 on the Poly-88`, the voice line (`Voice: 2026,
the rules improved on the same chip.   ESC: 1976`), and the opening "HI, MY NAME IS POLY. HOW CAN I HELP?" spoken
word by word under `Spoken:`, with the SC-01's phoneme names. Type a line and RETURN to hear it; RETURN alone
repeats it; ESC changes the voice; CTRL-C stops.

## Build it

**Tools (pinned, in this repository):** Node.js 22.18 or newer (it runs the TypeScript build as it is, by type stripping); the ASM80 assembler 1.11.14 (Martin Maly, MIT), a pinned copy in `tools/asm80` with its three small dependencies; the tape and disk writers of `../poly-88-sings-christmas-carols/src` and
`shared/poly88-tape`.

**One command** (from the repository's root): `sh poly88/build.sh`.

`node build.ts dist 1.2.0` in this folder (also `npm run build`) writes `dist/poly-speaks-1.2.0.cas`, `.wav`,
`.dsk` and the listings:

| Image (`../images/`) | SHA-256 |
|---|---|
| `poly-speaks-1.2.0.cas` | `25dc88db3fd98dd058e055cc0009e1ad93e97b8b45852723cd88e92830a37e59` |
| `poly-speaks-1.2.0.wav` | `d0bd4381ab8ec0afbb29d5bd52cadb2e8bd1504aa62c7b92fcf22efe8edce443` |
| `poly-speaks-1.2.0.dsk` | `40d35e95f058d949d0a89426fc9ab2ebefc68f3ea6ef0eb741e899ffc8d9e44f` |

**Verify:** `sh poly88/build.sh` (each built file `cmp`ared with its image, then `sha256sum -c` on
`../images/SHA256SUMS`).

**Linux, macOS, Windows:** as for the other Node-built programs: the build is the same everywhere; `build.sh`
needs a POSIX shell (macOS: `shasum -a 256 -c`; Windows: Git Bash or WSL).

`tools/` holds the dictionary tools used while the rules were made (`node tools/dict-need.ts` and others);
the build does not need them. How the 2026 voice was made and measured: `../docs/poly-88-speaks-voice.md`.

## Licence

MIT (`LICENSE`), the project's own work of 2026, except:

- **Letter-to-sound rules** (`rules/eng_to_ipa.json`, `rules/ipa_to_votrax.json`): NRL Report 7948 (Elovitz,
  Johnson, McHugh, Shore, 1976, a US government work), as transcribed by Greg Kennedy (p5-NRL-TextToPhoneme),
  **the Unlicense**.
- **The word list** in `src/dictionary-ngsl.ts`: the New General Service List (Browne, Culligan, Phillips),
  **CC BY-SA 4.0**; that file is under CC BY-SA 4.0.

## Provenance

`PROVENANCE`. The images are byte for byte the media of the library pack `poly88.program.poly-speaks` 1.2.2
(program version 1.2.0).
