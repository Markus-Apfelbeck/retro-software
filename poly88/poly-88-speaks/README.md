# Poly-88 Speaks

(Formerly "Poly Speaks"; the program's own title line still says POLY SPEAKS in this version.)

**Run online:** [https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.poly-speaks&do=start](https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.poly-speaks&do=start) (opens the exhibit with the program loaded and started; checked as a visitor on 25 Nov 2026).

## What it is

Type English and the Votrax SC-01 on PAiA's SS-100 says it, the words on screen as they are spoken: two
voices, the 1976 rules (NRL Report 7948) and our 2026 rules on the same chip. New 8080 code of 2026 for the
PolyMorphic Poly-88 and the System 8813.

| Library pack (id, version) | Ready files |
|---|---|
| `poly88.program.poly-speaks` 1.2.0 | `ready/poly-speaks-1.2.0.cas`, `.wav`, `.dsk` |

The library also has a bundle that starts it on the System 8813 (`poly88.bundle.poly-speaks-8813`).

## Ready to run

| File | sha256 |
|---|---|
| `ready/poly-speaks-1.2.0.cas` | `25dc88db3fd98dd058e055cc0009e1ad93e97b8b45852723cd88e92830a37e59` |
| `ready/poly-speaks-1.2.0.dsk` | `40d35e95f058d949d0a89426fc9ab2ebefc68f3ea6ef0eb741e899ffc8d9e44f` |
| `ready/poly-speaks-1.2.0.wav` | `d0bd4381ab8ec0afbb29d5bd52cadb2e8bd1504aa62c7b92fcf22efe8edce443` |

Each file is listed in `../READY.sha256` too. `npm run verify` at the repository's root builds the program
and checks that the ready files are byte for byte what the build writes.

## How to build

```sh
npm ci                     # once, at the repository's root
cd poly88/poly-88-speaks
npm run build              # = vite-node build.ts dist 1.2.0
```
The Poly-88 tape and Exec disk writers are those of Poly-88 Sings Christmas Carols (`../poly-88-sings-christmas-carols/src`). `tools/` holds
the dictionary tools used while the rules were made.

The build is reproducible: the same sources give the same bytes, on any machine with Node 22.18 or newer.

## How to run it

- **Machine:** a Poly-88 with Monitor 4.0 and 32 KB (the program is 17,124 bytes at 2000H), or a System 8813 under Exec; PAiA's SS-100 speech
  board (the Votrax SC-01).
- **Tape:** play `poly-speaks-1.2.0.wav` into the cassette interface and load it with the Monitor's tape load;
  it starts by itself. **Disk:** write `poly-speaks-1.2.0.dsk` to a single-density disk and run it under Exec.
- **In our emulator:** the link below loads the tape and starts it with the SS-100 plugged in. Browsers keep
  the sound off until the page is touched once.

## Licence

MIT (`LICENSE`), our own work of 2026, except:

- **Letter-to-sound rules** (`rules/eng_to_ipa.json`, `rules/ipa_to_votrax.json`): NRL Report 7948 (Elovitz
  et al., 1976, a US government work), as transcribed by Greg Kennedy (p5-NRL-TextToPhoneme), **the
  Unlicense**.
- **The word list** in `src/dictionary-ngsl.ts`: the New General Service List (Browne, Culligan, Phillips),
  **CC BY-SA 4.0**; that file is under CC BY-SA 4.0.
- ASM80 1.11.14 (Martin Maly, MIT), installed from npm at build time.

## Provenance

Imported on 25 Nov 2026 from the calculator and computer museum project's repository (`tools/poly88-speaks` at main 4498714c9); the ready files are byte for byte the library pack's media.
