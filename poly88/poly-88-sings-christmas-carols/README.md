# Poly-88 Sings Christmas Carols

(Formerly "The Christmas Player" for the Poly-88; the program's own title screen still says THE CHRISTMAS PLAYER in this version.)

**Run online:** [https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.christmas-player&do=start](https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.christmas-player&do=start) (opens the exhibit with the program loaded and started; checked as a visitor on 25 Nov 2026).

## What it is

Six carols on PAiA's 8780 D/A converter, Handel's "For unto us" among them: new 8080 code of 2026 with a
fast arpeggio for the chords, for the PolyMorphic Poly-88 and the System 8813. The same build writes the
cassette tape (as `.cas` bytes and as a playable `.wav`) and an Exec disk.

| Library pack (id, version) | Ready files |
|---|---|
| `poly88.program.christmas-player` 1.1.2 (its media are the build of program version 1.1.1) | `ready/christmas-player-1.1.1.cas`, `.wav`, `.dsk` |

The library also has a bundle that starts it on the System 8813 (`poly88.bundle.christmas-player-8813`).

## Ready to run

| File | sha256 |
|---|---|
| `ready/christmas-player-1.1.1.cas` | `dd4c8a7b9cb1ed5cefd9352adeb84e77d9eefbf5e57baaa630a10e60acf44b9b` |
| `ready/christmas-player-1.1.1.dsk` | `a8d60e2dce830c24b01f9f14a7b7e0d890c2dcc44c48d735f303938f9b5d17dc` |
| `ready/christmas-player-1.1.1.wav` | `6ec978bf9ad240092e95b1d9364d38dcacfbf9c5c73f04e1ac0ba220d2c337dc` |

Each file is listed in `../READY.sha256` too. `npm run verify` at the repository's root builds the program
and checks that the ready files are byte for byte what the build writes.

## How to build

```sh
npm ci                     # once, at the repository's root
cd poly88/poly-88-sings-christmas-carols
npm run build              # = vite-node build.ts dist 1.1.1
```
`dist/christmas-player-1.1.1.cas`, `.wav`, `.dsk` and the two listings. `build.ts` also takes another score
(`--score <file> --title --credit --source --id`); `tools/messiah-*.py` are the tools that reduced the
Messiah edition to the score's note events.

The build is reproducible: the same sources give the same bytes, on any machine with Node 22.18 or newer.

## How to run it

- **Machine:** a Poly-88 with Monitor 4.0 and memory up to 43FFH (the program is 9,141 bytes at 2000H), or a System 8813 under Exec; PAiA's 8780 D/A
  on port FFh.
- **Tape:** play `christmas-player-1.1.1.wav` (Polyphase, 2400 baud) into the cassette interface and load the
  name `XMAS` with the Monitor's tape load (P): a comment record, the program in 256-byte records from 2000H and
  an auto-execute record. The `.cas` is the same records as bytes, for emulators.
- **Disk:** write `christmas-player-1.1.1.dsk` (89,600 bytes, PolyMorphic single density) to a 5.25-inch disk;
  under Exec run `Christmas` (the program `Christmas.GO`, 3200H).
- **In our emulator:** the link below loads the tape and starts it. Browsers keep the sound off until the
  page is touched once ("Tap for sound").

## Licence

MIT (`LICENSE`), our own work of 2026, except:

- **Carol 6 ("For unto us"):** after Nicolas Sceaux's LilyPond edition of Handel's *Messiah*
  (github.com/nsceaux/nenuvar, commit 4a3ac1ba1992), **CC BY-SA 4.0**: its note events in `src/carols.ts`
  and the carol as built into the media are under CC BY-SA 4.0. The other five carols are public-domain
  melodies, each with its source in `src/carols.ts`.
- ASM80 1.11.14 (Martin Maly, MIT), installed from npm at build time.

## Provenance

Imported on 25 Nov 2026 from the calculator and computer museum project's repository (`tools/poly88-christmas` at main 4498714c9; the tape writer from its components `periph.tape-codec-poly88` 1.2.11 and `periph.tape-restore` 3.7.0, now `shared/poly88-tape`); the ready files are byte for byte the library pack's media.
